import Clock_Concurrency

/// A type-erased clock: rule.codes' `Clock.Any`, read as offsets from the instant the clock was erased at.
///
/// The documentation of Point-Free's `AnyClock` holds for it.
public final class AnyClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {
    public struct Instant: InstantProtocol {
        fileprivate let offset: Duration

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

    private let base: Clock::Clock.`Any`<Duration>
    private let start: Clock::Clock.`Any`<Duration>.Instant

    public init<C: _Concurrency::Clock>(_ clock: C) where C.Instant.Duration == Duration {
        let base = Clock::Clock.`Any`(Sending(base: clock))
        self.base = base
        self.start = base.now
    }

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

/// Any clock as a `Clock.Nonsending` of rule.codes, which `Clock.Any` wraps: Point-Free's `AnyClock` takes every
/// clock, also one whose sleep leaves the caller's actor.
private struct Sending<Base: _Concurrency::Clock>: Clock::Clock.Nonsending {
    let base: Base

    var now: Base.Instant { base.now }

    var minimumResolution: Base.Instant.Duration { base.minimumResolution }

    func sleep(until deadline: Base.Instant, tolerance: Base.Instant.Duration?) async throws {
        try await base.sleep(until: deadline, tolerance: tolerance)
    }
}
