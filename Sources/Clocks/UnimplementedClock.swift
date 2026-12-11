#if (canImport(RegexBuilder) || !os(macOS) && !targetEnvironment(macCatalyst))
    import ConcurrencyExtras
    import Foundation
    import IssueReporting

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    @frozen public struct UnimplementedClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {
        @frozen public struct Instant: InstantProtocol {
            fileprivate let instant: AnyClock<Duration>.Instant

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

        private let base: AnyClock<Duration>
        private let name: String
        private let fileID: StaticString
        private let filePath: StaticString
        private let line: UInt
        private let column: UInt

        public init<C: _Concurrency::Clock>(
            _ base: C,
            name: String = "\(C.self)",
            fileID: StaticString = #fileID,
            filePath: StaticString = #filePath,
            line: UInt = #line,
            column: UInt = #column
        ) where C.Duration == Duration {
            self.base = AnyClock(base)
            self.name = name
            self.fileID = fileID
            self.filePath = filePath
            self.line = line
            self.column = column
        }

        public init(
            name: String = "Clock",
            now: ImmediateClock<Duration>.Instant = .init(),
            fileID: StaticString = #fileID,
            filePath: StaticString = #filePath,
            line: UInt = #line,
            column: UInt = #column
        ) {
            self.init(
                ImmediateClock(now: now),
                name: name,
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
        }

        public var now: Instant {
            reportIssue(
                "Unimplemented: \(self.name).now",
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            return Instant(instant: self.base.now)
        }

        public var minimumResolution: Duration {
            reportIssue(
                "Unimplemented: \(self.name).minimumResolution",
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            return self.base.minimumResolution
        }

        public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
            reportIssue(
                "Unimplemented: \(self.name).sleep",
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            try await self.base.sleep(until: deadline.instant, tolerance: tolerance)
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension UnimplementedClock where Duration == Swift.Duration {
        public init(name: String = "Clock") {
            self.init(name: name, now: .init())
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension _Concurrency::Clock where Self == UnimplementedClock<Swift.Duration> {
        public static func unimplemented(
            fileID: StaticString = #fileID,
            filePath: StaticString = #filePath,
            line: UInt = #line,
            column: UInt = #column
        ) -> Self {
            UnimplementedClock(fileID: fileID, filePath: filePath, line: line, column: column)
        }
    }
#endif
