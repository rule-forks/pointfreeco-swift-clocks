import ConcurrencyExtras
import Synchronization

public final class ImmediateClock<Duration>: _Concurrency::Clock
where
    Duration: DurationProtocol,
    Duration: Hashable
{

    // SAFETY: `Clock.now` is synchronous, so no actor; an instant of a generic duration has no atomic form.
    private let instant: Mutex<Instant>

    public init(now: Instant = .init()) {
        self.instant = Mutex(now)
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

extension ImmediateClock {

    public var now: Instant {
        instant.withLock { $0 }
    }

    public var minimumResolution: Duration {
        .zero
    }

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try Task.checkCancellation()
        instant.withLock { $0 = deadline }
        await Task.megaYield()
    }
}
