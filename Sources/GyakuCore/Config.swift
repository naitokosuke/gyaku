import Foundation

/// The scrolling direction asked for one kind of scrolling.
///
/// `natural` and `classic` name the direction the content moves, whatever
/// the system's natural scrolling setting is; `unchanged` leaves the event
/// as macOS sent it.
public enum Direction: String, Codable, Sendable, CaseIterable {
    case natural, classic, unchanged
}

/// The horizontal direction: the same as the vertical one of that kind of
/// scrolling, or a direction of its own.
public enum Horizontal: Equatable, Sendable {
    case match
    case direction(Direction)
}

extension Horizontal: Codable {
    public init(from decoder: Decoder) throws {
        let name = try decoder.singleValueContainer().decode(String.self)
        if name == "match" {
            self = .match
        } else if let direction = Direction(rawValue: name) {
            self = .direction(direction)
        } else {
            throw Config.InvalidConfig(
                description: "horizontal must be match, natural, classic or unchanged, not \"\(name)\"")
        }
    }

    public func encode(to encoder: Encoder) throws {
        var c = encoder.singleValueContainer()
        switch self {
        case .match: try c.encode("match")
        case .direction(let d): try c.encode(d.rawValue)
        }
    }
}

/// The JSON config. Nix writes it; every field is optional, and an unknown
/// field is an error, so a typo never goes unnoticed.
///
///     {
///       "wheel": "classic",
///       "continuous": "unchanged",
///       "horizontal": "match",
///       "diagnostics": false
///     }
public struct Config: Codable, Equatable, Sendable {
    /// Scrolling with a wheel, which comes in lines (not continuous).
    public var wheel: Direction
    /// Continuous scrolling: trackpads and the Magic Mouse.
    public var continuous: Direction
    public var horizontal: Horizontal
    /// Log one line per scroll event: whether it is continuous, whether
    /// macOS applied natural scrolling, the process that posted it and what
    /// gyaku did. For checking gyaku on a real Mac.
    public var diagnostics: Bool

    public init(wheel: Direction = .classic,
                continuous: Direction = .unchanged,
                horizontal: Horizontal = .match,
                diagnostics: Bool = false) {
        self.wheel = wheel
        self.continuous = continuous
        self.horizontal = horizontal
        self.diagnostics = diagnostics
    }

    enum CodingKeys: String, CodingKey, CaseIterable {
        case wheel, continuous, horizontal, diagnostics
    }

    struct AnyKey: CodingKey {
        var stringValue: String
        var intValue: Int? { nil }
        init(stringValue: String) { self.stringValue = stringValue }
        init?(intValue: Int) { nil }
    }

    public init(from decoder: Decoder) throws {
        let all = try decoder.container(keyedBy: AnyKey.self)
        let known = Set(CodingKeys.allCases.map(\.rawValue))
        for key in all.allKeys.map(\.stringValue).sorted() where !known.contains(key) {
            throw InvalidConfig(description: "unknown field \"\(key)\"")
        }
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = Config()
        wheel = try Self.direction(c, .wheel) ?? d.wheel
        continuous = try Self.direction(c, .continuous) ?? d.continuous
        horizontal = try c.decodeIfPresent(Horizontal.self, forKey: .horizontal) ?? d.horizontal
        diagnostics = try c.decodeIfPresent(Bool.self, forKey: .diagnostics) ?? d.diagnostics
    }

    /// Decodes a direction with an error that names the field and the
    /// values it takes, rather than Foundation's generic one.
    static func direction(_ c: KeyedDecodingContainer<CodingKeys>, _ key: CodingKeys) throws -> Direction? {
        guard let name = try c.decodeIfPresent(String.self, forKey: key) else { return nil }
        guard let direction = Direction(rawValue: name) else {
            throw InvalidConfig(
                description: "\(key.rawValue) must be natural, classic or unchanged, not \"\(name)\"")
        }
        return direction
    }

    public static func decode(_ data: Data) throws -> Config {
        do {
            return try JSONDecoder().decode(Config.self, from: data)
        } catch let error as InvalidConfig {
            throw error
        } catch DecodingError.typeMismatch(_, let context), DecodingError.valueNotFound(_, let context) {
            let field = context.codingPath.map(\.stringValue).joined(separator: ".")
            throw InvalidConfig(description: field.isEmpty
                ? "the config must be a JSON object"
                : "\(field) has the wrong type")
        } catch {
            throw InvalidConfig(description: "not valid JSON: \(error)")
        }
    }

    public struct InvalidConfig: Error, CustomStringConvertible {
        public var description: String
    }
}
