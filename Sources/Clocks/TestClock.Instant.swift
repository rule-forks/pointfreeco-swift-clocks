import Clock_Concurrency
import ConcurrencyExtras
import IssueReporting
import Synchronization

extension TestClock {
    public struct Instant: InstantProtocol {
        internal let offset: Duration

        public init(offset: Duration = .zero) {
            self.offset = offset
        }
    }
}

extension TestClock.Instant {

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
