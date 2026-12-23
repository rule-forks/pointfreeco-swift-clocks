import Clock_Concurrency

public final class AnyClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {

    private let base: Clock::Clock.`Any`<Duration>
    private let start: Clock::Clock.`Any`<Duration>.Instant

    public init<C: _Concurrency::Clock>(_ clock: C) where C.Instant.Duration == Duration {
        let base = Clock::Clock.`Any`(clock)
        self.base = base
        self.start = base.now
    }
}

extension AnyClock {

    public var minimumResolution: Duration {
        base.minimumResolution
    }

    public var now: Instant {
        Instant(offset: start.duration(to: base.now))
    }

    public func sleep(until deadline: Instant, tolerance: Duration? = nil) async throws {
        try await base.sleep(until: start.advanced(by: deadline.offset), tolerance: tolerance)
    }
}
