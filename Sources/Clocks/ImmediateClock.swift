import ConcurrencyExtras
import Synchronization

/// A clock that does not suspend when sleeping.
///
/// The documentation of Point-Free's `ImmediateClock` holds for it.
public final class ImmediateClock<Duration>: _Concurrency::Clock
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
