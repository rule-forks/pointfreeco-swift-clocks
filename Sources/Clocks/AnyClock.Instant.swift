import Clock_Concurrency

extension AnyClock {
    public struct Instant: InstantProtocol {
        internal let offset: Duration
    }
}

extension AnyClock.Instant {

    public func advanced(by duration: Duration) -> Self {
        .init(offset: self.offset + duration)
    }

    public func duration(to other: Self) -> Duration {
        other.offset - self.offset
    }

    public static func < (lhs: Self, rhs: Self) -> Bool {
        lhs.offset < rhs.offset
    }
}
