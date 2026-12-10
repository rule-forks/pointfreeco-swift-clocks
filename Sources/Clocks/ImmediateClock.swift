import Clock_Concurrency
import ConcurrencyExtras
import Tagged
import Time

/// A clock that does not suspend when sleeping: rule.codes' `Clock.Immediate`, read as offsets.
///
/// The documentation of Point-Free's `ImmediateClock` holds for it, but for two things. The clock never moves
/// backwards: a sleep until an earlier instant leaves `now` where it is. And only a clock of `Swift.Duration` can
/// be made.
public final class ImmediateClock<Duration>: Sendable
where
    Duration: DurationProtocol,
    Duration: Hashable
{
    public struct Instant: InstantProtocol {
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

    private let base: Clock::Clock.Immediate

    public init(now: Instant) where Duration == Swift.Duration {
        self.base = Clock::Clock.Immediate(now: Self.origin.advanced(by: now.offset))
    }
}

extension ImmediateClock where Duration == Swift.Duration {
    private static var origin: Clock::Clock.Immediate.Instant {
        .init(Time.Instant(secondsSinceUnixEpoch: 0))
    }

    public convenience init() {
        self.init(now: .init())
    }
}

extension ImmediateClock: _Concurrency::Clock where Duration == Swift.Duration {
    public var now: Instant {
        Instant(offset: Self.origin.duration(to: base.now))
    }

    public var minimumResolution: Duration {
        base.minimumResolution
    }

    public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
        try await base.sleep(until: Self.origin.advanced(by: deadline.offset), tolerance: tolerance)
        await Task.megaYield()
    }
}

extension _Concurrency::Clock where Self == ImmediateClock<Swift.Duration> {
    /// A clock that does not suspend when sleeping.
    ///
    /// Constructs and returns an ``ImmediateClock``
    ///
    /// > Important: Due to [a bug in Swift <6](https://github.com/apple/swift/issues/61645), this
    /// > static value cannot be used in an existential context:
    /// >
    /// > ```swift
    /// > let clock: any Clock<Duration> = .immediate  // 🛑
    /// > ```
    /// >
    /// > To work around this bug, construct an immediate clock directly:
    /// >
    /// > ```swift
    /// > let clock: any Clock<Duration> = ImmediateClock()  // ✅
    /// > ```
    public static var immediate: Self {
        ImmediateClock()
    }
}
