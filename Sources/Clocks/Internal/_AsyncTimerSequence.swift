// ===----------------------------------------------------------------------===//
//
// This source file is part of the Swift Async Algorithms open source project
//
// Copyright (c) 2022 Apple Inc. and the Swift project authors
// Licensed under Apache License v2.0 with Runtime Library Exception
//
// See https://swift.org/LICENSE.txt for license information
//
// ===----------------------------------------------------------------------===//
//
// Changed by rule.codes from the original. The changes are in the history of this repository.

#if (canImport(RegexBuilder) || !os(macOS) && !targetEnvironment(macCatalyst))

    @available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
    public struct _AsyncTimerSequence<C: _Concurrency::Clock>: AsyncSequence {

        let clock: C
        let interval: C.Instant.Duration
        let tolerance: C.Instant.Duration?

        init(interval: C.Instant.Duration, tolerance: C.Instant.Duration? = nil, clock: C) {
            self.clock = clock
            self.interval = interval
            self.tolerance = tolerance
        }
    }

    @available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
    extension _AsyncTimerSequence: Sendable {}

    @available(macOS 13.0, iOS 16.0, watchOS 9.0, tvOS 16.0, *)
    extension _AsyncTimerSequence {
        public typealias Element = C.Instant

        public func makeAsyncIterator() -> Iterator {
            Iterator(interval: interval, tolerance: tolerance, clock: clock)
        }
    }
#endif
