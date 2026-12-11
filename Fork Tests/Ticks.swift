/// A duration that is not `Swift.Duration`: a count of ticks.
struct Ticks: DurationProtocol, Hashable {
    var count: Int

    init(_ count: Int) {
        self.count = count
    }
}

extension Ticks {

    static var zero: Ticks { Ticks(0) }

    static func + (lhs: Ticks, rhs: Ticks) -> Ticks { Ticks(lhs.count + rhs.count) }

    static func - (lhs: Ticks, rhs: Ticks) -> Ticks { Ticks(lhs.count - rhs.count) }

    static func / (lhs: Ticks, rhs: Int) -> Ticks { Ticks(lhs.count / rhs) }

    static func * (lhs: Ticks, rhs: Int) -> Ticks { Ticks(lhs.count * rhs) }

    static func / (lhs: Ticks, rhs: Ticks) -> Double { Double(lhs.count) / Double(rhs.count) }

    static func < (lhs: Ticks, rhs: Ticks) -> Bool { lhs.count < rhs.count }
}
