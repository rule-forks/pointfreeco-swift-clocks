import Clock_Concurrency
import ConcurrencyExtras
import IssueReporting
import Synchronization

public final class TestClock<Duration: DurationProtocol & Hashable>: _Concurrency::Clock {

    private let suspensions: Clock::Clock.Test.Suspensions<Instant>
    private let sleeper = Sleeper()
    // SAFETY: read synchronously by `now` and on cancellation, so no actor; several fields, so no atomic.
    private let state: Mutex<State>

    public init(now: Instant = .init()) {
        self.suspensions = Clock::Clock.Test.Suspensions(now: now)
        self.state = Mutex(State(now: now))
    }
}

extension TestClock {
    fileprivate actor Sleeper {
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
            let turned = Atomic(false)
            let turn = Task { @MainActor in turned.store(true, ordering: .sequentiallyConsistent) }
            defer { turn.cancel() }
            let limit = ContinuousClock.now.advanced(by: .milliseconds(100))
            while !turned.load(ordering: .sequentiallyConsistent), ContinuousClock.now < limit, !Task.isCancelled {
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

extension TestClock {

    public var minimumResolution: Duration {
        get { state.withLock { $0.minimumResolution } }
        set { state.withLock { $0.minimumResolution = newValue } }
    }

    public var now: Instant {
        state.withLock { $0.now }
    }

    public func sleep(until deadline: Instant, tolerance: Duration? = nil) async throws {
        try Task.checkCancellation()
        let id = state.withLock { state in
            defer { state.next &+= 1 }
            return state.next
        }
        try await withTaskCancellationHandler {
            let task = state.withLock { [suspensions, sleeper] state -> Task<Void, any Swift.Error>? in
                guard !Task.isCancelled, deadline >= state.now else { return nil }
                let task = Task {
                    try await sleeper.wait(in: suspensions, until: deadline) { _ in
                        self.state.withLock { $0.pending[id] == nil }
                    }
                }
                state.pending[id] = (deadline: deadline, task: task)
                return task
            }
            try await task?.value
        } onCancel: {
            state.withLock { $0.pending.removeValue(forKey: id) }?.task.cancel()
        }
        try Task.checkCancellation()
    }

    public func checkSuspension() async throws {
        await Task.megaYield()
        guard state.withLock({ $0.pending.isEmpty }) else { throw SuspensionError() }
    }

    public func advance(by duration: Duration = .zero) async {
        await self.advance(to: self.now.advanced(by: duration))
    }

    public func advance(to deadline: Instant) async {
        while self.now <= deadline {
            await Task.megaYield()
            let due: (next: Instant, tasks: [Task<Void, any Swift.Error>])? = state.withLock { state in
                guard
                    let next = state.pending.values.map(\.deadline).min(),
                    deadline >= next
                else {
                    state.now = deadline
                    return nil
                }
                state.now = next
                let reached = state.pending.filter { $0.value.deadline <= next }
                for id in reached.keys {
                    state.pending[id] = nil
                }
                return (next, reached.values.map(\.task))
            }
            guard let due else {
                await Task.megaYield()
                return
            }
            await suspensions.advance(to: due.next)
            for task in due.tasks {
                _ = await task.result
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

extension TestClock.Sleeper {
    func wait(
        in suspensions: Clock::Clock.Test.Suspensions<TestClock.Instant>,
        until deadline: TestClock.Instant,
        unless due: (_ now: TestClock.Instant) -> Bool
    ) async throws(CancellationError) {
        try await suspensions.wait(until: deadline, unless: due)
    }
}
