import ConcurrencyExtras
import IssueReporting

#if (canImport(RegexBuilder) || !os(macOS) && !targetEnvironment(macCatalyst))
    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension UnimplementedClock {
        public struct Instant: InstantProtocol {
            internal let instant: AnyClock<Duration>.Instant
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension UnimplementedClock.Instant {

        public func advanced(by duration: Duration) -> Self {
            Self(instant: self.instant.advanced(by: duration))
        }

        public func duration(to other: Self) -> Duration {
            self.instant.duration(to: other.instant)
        }

        public static func < (lhs: Self, rhs: Self) -> Bool {
            lhs.instant < rhs.instant
        }
    }
#endif
