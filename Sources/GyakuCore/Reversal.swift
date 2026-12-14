/// What gyaku knows about one scroll event.
public struct Scroll: Equatable, Sendable {
    /// `kCGScrollWheelEventIsContinuous`: trackpads and the Magic Mouse
    /// scroll continuously, wheels in lines.
    public var isContinuous: Bool
    /// `NSEvent.isDirectionInvertedFromDevice`: whether macOS already applied
    /// natural scrolling to this event.
    public var systemIsNatural: Bool
    /// Whether another process posted the event, rather than a device.
    public var isPosted: Bool

    public init(isContinuous: Bool, systemIsNatural: Bool, isPosted: Bool = false) {
        self.isContinuous = isContinuous
        self.systemIsNatural = systemIsNatural
        self.isPosted = isPosted
    }
}

/// Which axes of a scroll event to negate.
public struct Reversal: Equatable, Sendable {
    public var vertical: Bool
    public var horizontal: Bool

    public init(vertical: Bool, horizontal: Bool) {
        self.vertical = vertical
        self.horizontal = horizontal
    }

    public static let none = Reversal(vertical: false, horizontal: false)
}

extension Direction {
    /// Whether an axis has to be negated to scroll this way, given whether
    /// macOS already applied natural scrolling to it.
    func reverses(systemIsNatural: Bool) -> Bool {
        switch self {
        case .unchanged: return false
        case .natural: return !systemIsNatural
        case .classic: return systemIsNatural
        }
    }
}

extension Config {
    /// The direction asked for this kind of scrolling, vertically and
    /// horizontally.
    public func directions(continuous isContinuous: Bool) -> (vertical: Direction, horizontal: Direction) {
        let vertical = isContinuous ? continuous : wheel
        switch horizontal {
        case .match: return (vertical, vertical)
        case .direction(let d): return (vertical, d)
        }
    }

    /// Which axes to negate. Events that another process posted are left as
    /// they are, as Scroll Reverser does for apps by default: an app that
    /// posts scrolling has already chosen its direction.
    public func reversal(for scroll: Scroll) -> Reversal {
        if scroll.isPosted { return .none }
        let d = directions(continuous: scroll.isContinuous)
        return Reversal(vertical: d.vertical.reverses(systemIsNatural: scroll.systemIsNatural),
                        horizontal: d.horizontal.reverses(systemIsNatural: scroll.systemIsNatural))
    }
}
