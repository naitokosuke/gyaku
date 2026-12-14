import Testing
@testable import GyakuCore

/// The direction the content moves for one notch or swipe, as macOS would
/// deliver it after gyaku: `true` when it is natural.
private func endsNatural(systemIsNatural: Bool, reversed: Bool) -> Bool {
    systemIsNatural != reversed
}

@Suite struct ReversalTests {
    /// The defaults with natural scrolling on, which is how this Mac is set
    /// up: the wheel becomes classic and the trackpad stays natural.
    @Test func defaultsWithNaturalScrolling() {
        let c = Config()
        #expect(c.reversal(for: Scroll(isContinuous: false, systemIsNatural: true))
            == Reversal(vertical: true, horizontal: true))
        #expect(c.reversal(for: Scroll(isContinuous: true, systemIsNatural: true)) == .none)
    }

    /// With natural scrolling off, the default wheel is already classic.
    @Test func defaultsWithClassicScrolling() {
        let c = Config()
        #expect(c.reversal(for: Scroll(isContinuous: false, systemIsNatural: false)) == .none)
        #expect(c.reversal(for: Scroll(isContinuous: true, systemIsNatural: false)) == .none)
    }

    @Test func postedEventsAreLeftAlone() {
        let c = Config(wheel: .natural, continuous: .classic, horizontal: .direction(.classic))
        for continuous in [false, true] {
            for natural in [false, true] {
                let scroll = Scroll(isContinuous: continuous, systemIsNatural: natural, isPosted: true)
                #expect(c.reversal(for: scroll) == .none)
            }
        }
    }

    /// Every config and event: the result is the direction asked for,
    /// whatever the system setting, and unchanged never touches an axis.
    @Test(arguments: Direction.allCases, Direction.allCases)
    func everyCombination(wheel: Direction, continuous: Direction) {
        let horizontals: [Horizontal] = [.match] + Direction.allCases.map { .direction($0) }
        for horizontal in horizontals {
            let c = Config(wheel: wheel, continuous: continuous, horizontal: horizontal)
            for isContinuous in [false, true] {
                for systemIsNatural in [false, true] {
                    let r = c.reversal(for: Scroll(isContinuous: isContinuous, systemIsNatural: systemIsNatural))
                    let vertical = isContinuous ? continuous : wheel
                    let h: Direction
                    switch horizontal {
                    case .match: h = vertical
                    case .direction(let d): h = d
                    }
                    check(vertical, reversed: r.vertical, systemIsNatural: systemIsNatural)
                    check(h, reversed: r.horizontal, systemIsNatural: systemIsNatural)
                }
            }
        }
    }

    private func check(_ asked: Direction, reversed: Bool, systemIsNatural: Bool,
                       sourceLocation: SourceLocation = #_sourceLocation) {
        switch asked {
        case .unchanged:
            #expect(!reversed, sourceLocation: sourceLocation)
        case .natural:
            #expect(endsNatural(systemIsNatural: systemIsNatural, reversed: reversed),
                    sourceLocation: sourceLocation)
        case .classic:
            #expect(!endsNatural(systemIsNatural: systemIsNatural, reversed: reversed),
                    sourceLocation: sourceLocation)
        }
    }

    @Test func horizontalOfItsOwn() {
        let c = Config(wheel: .classic, continuous: .unchanged, horizontal: .direction(.unchanged))
        #expect(c.reversal(for: Scroll(isContinuous: false, systemIsNatural: true))
            == Reversal(vertical: true, horizontal: false))
        #expect(c.directions(continuous: false) == (.classic, .unchanged))
    }
}
