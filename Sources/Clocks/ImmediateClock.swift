import ConcurrencyExtras
import Synchronization

public final class ImmediateClock<Duration>: _Concurrency::Clock
where
    Duration: DurationProtocol,
    Duration: Hashable
{
    @frozen public struct Instant: InstantProtocol {
        fileprivate let offset: Duration

        public init(offset: Duration = .zero) {
            self.offset = offset
        }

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

    private let instant: Mutex<Instant>

    public var now: Instant {
        instant.withLock { $0 }
    }

    public var minimumResolution: Duration {
        .zero
    }

    public init(now: Instant = .init()) {
        self.instant = Mutex(now)
    }

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try Task.checkCancellation()
        instant.withLock { $0 = deadline }
        await Task.megaYield()
    }
}

extension ImmediateClock where Duration == Swift.Duration {
    public convenience init() {
        self.init(now: .init())
    }
}

extension _Concurrency::Clock where Self == ImmediateClock<Swift.Duration> {
    public static var immediate: Self {
        ImmediateClock()
    }
}
