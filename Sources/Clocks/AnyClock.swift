import Clock_Concurrency

public final class AnyClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {

    private let base: Clock::Clock.`Any`<Duration>
    private let start: Clock::Clock.`Any`<Duration>.Instant

    public init<C: _Concurrency::Clock>(_ clock: C) where C.Instant.Duration == Duration {
        let base = Clock::Clock.`Any`(Sending(base: clock))
        self.base = base
        self.start = base.now
    }
}

private struct Sending<Base: _Concurrency::Clock>: Clock::Clock.Nonsending {
    let base: Base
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

extension Sending {

    var now: Base.Instant { base.now }

    var minimumResolution: Base.Instant.Duration { base.minimumResolution }

    func sleep(until deadline: Base.Instant, tolerance: Base.Instant.Duration?) async throws {
        try await base.sleep(until: deadline, tolerance: tolerance)
    }
}
