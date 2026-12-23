import Clock_Concurrency
import ConcurrencyExtras
import IssueReporting
import Synchronization

public final class TestClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {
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

    private let suspensions: Clock::Clock.Test.Suspensions<Instant>
    private let sleeper = Sleeper()
    private let state: Mutex<State>

    public var minimumResolution: Duration {
        get { state.withLock { $0.minimumResolution } }
        set { state.withLock { $0.minimumResolution = newValue } }
    }

    public var now: Instant {
        state.withLock { $0.now }
    }

    public init(now: Instant = .init()) {
        self.suspensions = Clock::Clock.Test.Suspensions(now: now)
        self.state = Mutex(State(now: now))
    }

    public func sleep(until deadline: Instant, tolerance: Duration? = nil) async throws {
        try Task.checkCancellation()
        let sleep = state.withLock { [suspensions, sleeper] state -> (id: UInt64, task: Task<Void, any Swift.Error>)? in
            guard deadline >= state.now else { return nil }
            let id = state.next
            state.next &+= 1
            let task = Task {
                try await sleeper.wait(in: suspensions, until: deadline)
            }
            state.pending[id] = (deadline: deadline, task: task)
            return (id, task)
        }
        guard let sleep else { return }
        defer { state.withLock { $0.pending[sleep.id] = nil } }
        try await withTaskCancellationHandler {
            try await sleep.task.value
        } onCancel: {
            sleep.task.cancel()
            state.withLock { $0.pending[sleep.id] = nil }
        }
        try Task.checkCancellation()
    }

    public func checkSuspension() async throws {
        await Task.megaYield()
        while !state.withLock({ $0.pending.isEmpty }) {
            guard suspensions.isEmpty else { throw SuspensionError() }
            await Task.yield()
        }
    }

    public func advance(by duration: Duration = .zero) async {
        await self.advance(to: self.now.advanced(by: duration))
    }

    public func advance(to deadline: Instant) async {
        while self.now <= deadline {
            await Task.megaYield()
            let next: Instant? = state.withLock { state in
                guard
                    let next = state.pending.values.map(\.deadline).min(),
                    deadline >= next
                else {
                    state.now = deadline
                    return nil
                }
                state.now = next
                return next
            }
            guard let next else {
                await Task.megaYield()
                return
            }
            await suspensions.advance(to: next)
            while state.withLock({ $0.pending.values.contains { $0.deadline <= next } }) {
                await Task.yield()
                await suspensions.advance(to: next)
            }
        }
        await Task.megaYield()
    }

    public func run(
        timeout duration: Swift.Duration = .milliseconds(500),
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
    ) async {
        await self.run(
            timeout: duration,
            watchdog: ContinuousClock(),
            fileID: fileID,
            filePath: filePath,
            line: line,
            column: column
        )
    }

    package func run<Watchdog: _Concurrency::Clock<Swift.Duration>>(
        timeout duration: Swift.Duration,
        watchdog: Watchdog,
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
    ) async {
        do {
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask {
                    try await watchdog.sleep(for: duration)
                    let tasks = self.state.withLock { state in
                        defer { state.pending.removeAll() }
                        return state.pending.values.map(\.task)
                    }
                    for task in tasks {
                        task.cancel()
                    }
                    throw CancellationError()
                }
                group.addTask {
                    await Task.megaYield()
                    while true {
                        while let deadline = self.state.withLock({ $0.pending.values.map(\.deadline).min() }) {
                            try Task.checkCancellation()
                            await self.advance(by: self.now.duration(to: deadline))
                        }
                        guard await self.settles() else { break }
                    }
                }
                try await group.next()
                group.cancelAll()
            }
        } catch {
            reportIssue(
                """
                Expected all sleeps to finish, but some are still suspending after \(duration).

                There are sleeps suspending. This could mean you are not advancing the test clock far \
                enough for your feature to execute its logic, or there could be a bug in your feature's \
                logic.

                You can also increase the timeout of 'run' to be greater than \(duration).
                """,
                fileID: fileID,
                filePath: filePath,
                line: line,
                column: column
            )
        }
    }
}

extension TestClock {
    private actor Sleeper {
        func wait(in suspensions: Clock::Clock.Test.Suspensions<Instant>, until deadline: Instant) async throws {
            try await suspensions.wait(until: deadline)
        }
    }

    private struct State {
        var now: Instant
        var minimumResolution: Duration = .zero
        var next: UInt64 = 0
        var pending: [UInt64: (deadline: Instant, task: Task<Void, any Swift.Error>)] = [:]
    }
}

extension TestClock {
    private func settles() async -> Bool {
        for _ in 0..<3 {
            let turned = Mutex(false)
            let turn = Task { @MainActor in turned.withLock { $0 = true } }
            defer { turn.cancel() }
            for _ in 0..<25 where !turned.withLock({ $0 }) {
                await Task.megaYield()
            }
            await Task.megaYield()
            if state.withLock({ !$0.pending.isEmpty }) { return true }
        }
        return false
    }
}

extension TestClock where Duration == Swift.Duration {
    public convenience init() {
        self.init(now: .init())
    }
}

extension _Concurrency::Clock where Self == TestClock<Swift.Duration> {
    public static var test: Self {
        TestClock()
    }
}
