#if (canImport(RegexBuilder) || !os(macOS) && !targetEnvironment(macCatalyst)) && canImport(SwiftUI)
    public import SwiftUI

    @available(macOS 13, iOS 16, watchOS 9, tvOS 16, *)
    extension EnvironmentValues {
        public var continuousClock: any _Concurrency::Clock<Duration> {
            get { self[ContinuousClockKey.self] }
            set { self[ContinuousClockKey.self] = newValue }
        }

        public var suspendingClock: any _Concurrency::Clock<Duration> {
            get { self[SuspendingClockKey.self] }
            set { self[SuspendingClockKey.self] = newValue }
        }
    }

    @available(macOS 13, iOS 16, watchOS 9, tvOS 16, *)
    private enum ContinuousClockKey: EnvironmentKey {
    }

    @available(macOS 13, iOS 16, watchOS 9, tvOS 16, *)
    private enum SuspendingClockKey: EnvironmentKey {
    }

    @available(macOS 13, iOS 16, watchOS 9, tvOS 16, *)
    extension ContinuousClockKey {
        static let defaultValue: any _Concurrency::Clock<Duration> = ContinuousClock()
    }

    @available(macOS 13, iOS 16, watchOS 9, tvOS 16, *)
    extension SuspendingClockKey {
        static let defaultValue: any _Concurrency::Clock<Duration> = SuspendingClock()
    }
#endif
