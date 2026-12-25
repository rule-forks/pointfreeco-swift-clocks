#if (canImport(RegexBuilder) || !os(macOS) && !targetEnvironment(macCatalyst))
    import ConcurrencyExtras
    import IssueReporting

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    public struct UnimplementedClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {

        private let base: Base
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
            self.base = .erased(AnyClock(base))
            self.name = name
            self.fileID = fileID
            self.filePath = filePath
            self.line = line
            self.column = column
        }

        public init(
            name: String = "Clock",
            now _: ImmediateClock<Duration>.Instant = .init(),
            fileID: StaticString = #fileID,
            filePath: StaticString = #filePath,
            line: UInt = #line,
            column: UInt = #column
        ) {
            self.base = .immediate(ImmediateClock())
            self.name = name
            self.fileID = fileID
            self.filePath = filePath
            self.line = line
            self.column = column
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

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension UnimplementedClock {

        public var now: Instant {
            reportIssue(
                "Unimplemented: \(self.name).now",
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            switch self.base {
            case .immediate(let clock): return Instant(instant: .init(offset: clock.now.offset))
            case .erased(let clock): return Instant(instant: clock.now)
            }
        }

        public var minimumResolution: Duration {
            reportIssue(
                "Unimplemented: \(self.name).minimumResolution",
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            switch self.base {
            case .immediate(let clock): return clock.minimumResolution
            case .erased(let clock): return clock.minimumResolution
            }
        }

        public func sleep(until deadline: Instant, tolerance: Duration?) async throws {
            reportIssue(
                "Unimplemented: \(self.name).sleep",
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
            switch self.base {
            case .immediate(let clock):
                try await clock.sleep(until: .init(offset: deadline.instant.offset), tolerance: tolerance)

            case .erased(let clock):
                try await clock.sleep(until: deadline.instant, tolerance: tolerance)
            }
        }
    }

    @available(iOS 16, macOS 13, tvOS 16, watchOS 9, *)
    extension UnimplementedClock {

        private enum Base {
            case immediate(ImmediateClock<Duration>)
            case erased(AnyClock<Duration>)
        }
    }
#endif
