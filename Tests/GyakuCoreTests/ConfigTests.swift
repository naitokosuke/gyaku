import Foundation
import Testing
@testable import GyakuCore

@Suite struct ConfigTests {
    @Test func emptyObjectGivesDefaults() throws {
        let c = try Config.decode(Data("{}".utf8))
        #expect(c == Config())
        #expect(c.wheel == .classic)
        #expect(c.continuous == .unchanged)
        #expect(c.horizontal == .match)
        #expect(!c.diagnostics)
    }

    @Test func fullConfig() throws {
        let json = """
        {"wheel": "natural", "continuous": "classic", "horizontal": "unchanged", "diagnostics": true}
        """
        let c = try Config.decode(Data(json.utf8))
        #expect(c == Config(wheel: .natural, continuous: .classic,
                            horizontal: .direction(.unchanged), diagnostics: true))
    }

    @Test func horizontalTakesEveryDirection() throws {
        for d in Direction.allCases {
            let c = try Config.decode(Data(#"{"horizontal": "\#(d.rawValue)"}"#.utf8))
            #expect(c.horizontal == .direction(d))
        }
    }

    @Test func roundTrips() throws {
        let c = Config(wheel: .natural, continuous: .classic, horizontal: .direction(.classic))
        #expect(try Config.decode(JSONEncoder().encode(c)) == c)
        #expect(try Config.decode(JSONEncoder().encode(Config())) == Config())
    }

    @Test(arguments: [
        (#"{"wheel": "reversed"}"#, #"wheel must be natural, classic or unchanged, not "reversed""#),
        (#"{"continuous": "Natural"}"#, #"continuous must be natural, classic or unchanged, not "Natural""#),
        (#"{"horizontal": "vertical"}"#,
         #"horizontal must be match, natural, classic or unchanged, not "vertical""#),
        (#"{"wheel": true}"#, "wheel has the wrong type"),
        (#"{"horizontal": 1}"#, "horizontal has the wrong type"),
        (#"{"diagnostics": "yes"}"#, "diagnostics has the wrong type"),
        (#"{"step_lines": 3}"#, #"unknown field "step_lines""#),
        (#"{"whel": "classic", "a": 1}"#, #"unknown field "a""#),
        (#"["classic"]"#, "the config must be a JSON object"),
    ])
    func rejects(json: String, message: String) {
        do {
            _ = try Config.decode(Data(json.utf8))
            Issue.record("accepted \(json)")
        } catch {
            #expect("\(error)" == message)
        }
    }

    @Test func rejectsBrokenJSON() {
        #expect(throws: Config.InvalidConfig.self) {
            try Config.decode(Data("{".utf8))
        }
    }
}
