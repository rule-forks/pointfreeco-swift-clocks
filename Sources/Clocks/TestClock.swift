import Clock_Concurrency
import ConcurrencyExtras
import IssueReporting
import Synchronization

/// A clock whose time a test moves.
///
/// The documentation of Point-Free's `TestClock` holds for it. The sleeps wait in a `Clock.Test.Suspensions` of
/// rule.codes' clock, which keeps their order and wakes them. That takes no sleep from outside an actor, and
/// Point-Free's clock sleeps from anywhere, so each sleep here waits on an actor of the clock's own, in a task of
/// its own. `now`, the yields around every step and the time limit of `run` are Point-Free's, and are kept here.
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

    /// Throws an error if there are active sleeps on the clock.
    ///
    /// This can be useful for proving that your feature will not perform any more time-based
    /// asynchrony. For example, the following will throw because the clock has an active suspension
    /// scheduled:
    ///
    /// ```swift
    /// let clock = TestClock()
    /// Task {
    ///   try await clock.sleep(for: .seconds(1))
    /// }
    /// try await clock.checkSuspension()
    /// ```
    ///
    /// However, the following will not throw because advancing the clock has finished the suspension:
    ///
    /// ```swift
    /// let clock = TestClock()
    /// Task {
    ///   try await clock.sleep(for: .seconds(1))
    /// }
    /// await clock.advance(for: .seconds(1))
    /// try await clock.checkSuspension()
    /// ```
    public func checkSuspension() async throws {
        await Task.megaYield()
        // A sleep listed here that the suspensions do not hold is on its way in or out: yield until it is either.
        while !state.withLock({ $0.pending.isEmpty }) {
            guard suspensions.isEmpty else { throw SuspensionError() }
            await Task.yield()
        }
    }

    /// Advances the test clock's internal time by the duration.
    ///
    /// See the documentation for ``TestClock`` to see how to use this method.
    public func advance(by duration: Duration = .zero) async {
        await self.advance(to: self.now.advanced(by: duration))
    }

    /// Advances the test clock's internal time to the deadline.
    ///
    /// See the documentation for ``TestClock`` to see how to use this method.
    public func advance(to deadline: Instant) async {
        while self.now <= deadline {
            await Task.megaYield()
            // One step, as Point-Free's: to the earliest sleep that is due, or else to the deadline.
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
            // Each sleep here passes through a task and an actor on its way in and out, which Point-Free's does
            // not. So the step ends only when every sleep it is due for has returned to its caller.
            await suspensions.advance(to: next)
            while state.withLock({ $0.pending.values.contains { $0.deadline <= next } }) {
                await Task.yield()
                await suspensions.advance(to: next)
            }
        }
        await Task.megaYield()
    }

    /// Runs the clock until it has no scheduled sleeps left.
    ///
    /// This method is useful for letting a clock run to its end without having to explicitly account
    /// for each sleep. For example, suppose you have a feature that runs a timer for 10 ticks, and
    /// each tick it increments a counter. If you don't want to worry about advancing the timer for
    /// each tick, you can instead just `run` the clock out:
    ///
    /// ```swift
    /// func testTimer() async {
    ///   let clock = TestClock()
    ///   let count = ActorIsolated(0)
    ///
    ///   Task {
    ///     for await _ in clock.timer(interval: .seconds(1)).prefix(10) {
    ///       await count.withValue { $0 += 1 }
    ///     }
    ///   }
    ///
    ///   await clock.run()
    ///   let finalCount = await count.value
    ///   XCTAssertEqual(finalCount, 10)
    /// }
    /// ```
    ///
    /// It is possible to run a clock that never finishes, hence the `timeout` parameter.
    ///
    /// ```swift
    /// let clock = TestClock()
    ///
    /// Task {
    ///   while true {
    ///     try await clock.sleep(for: .seconds(1))
    ///   }
    /// }
    ///
    /// await clock.run()
    /// ```
    ///
    /// - Parameter duration: The amount of time to allow for all work on the clock to finish.
    public func run(
        timeout duration: Swift.Duration = .milliseconds(500),
        fileID: StaticString = #fileID,
        filePath: StaticString = #filePath,
        line: UInt = #line,
        column: UInt = #column
    ) async {
        do {
            try await withThrowingTaskGroup(of: Void.self) { group in
                group.addTask {
                    try await Task.sleep(until: .now.advanced(by: duration), clock: .continuous)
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

/// An error that indicates there are actively suspending sleeps scheduled on the clock.
///
/// This error is thrown automatically by ``TestClock/checkSuspension()`` if there are actively
/// suspending sleeps scheduled on the clock.
public struct SuspensionError: Error {}

extension TestClock {
    /// The actor every sleep of the clock waits on, since the suspensions take no sleep from outside an actor.
    private actor Sleeper {
        func wait(in suspensions: Clock::Clock.Test.Suspensions<Instant>, until deadline: Instant) async throws {
            try await suspensions.wait(until: deadline)
        }
    }

    /// The time Point-Free's clock shows, and the sleeps that have not returned: the deadline of each, for the next
    /// step of an advance, and its task, which the time limit of `run` cancels.
    private struct State {
        var now: Instant
        var minimumResolution: Duration = .zero
        var next: UInt64 = 0
        var pending: [UInt64: (deadline: Instant, task: Task<Void, any Swift.Error>)] = [:]
    }
}

extension TestClock {
    /// Gives work that a sleep woke a few more turns to reach its next sleep, and answers whether a sleep is
    /// pending then.
    ///
    /// Work on the main actor needs the main thread for that, which a busy machine gives late, long after the
    /// yields of `megaYield` are through. So each turn also waits until the main actor has run once, or else, where
    /// the main thread is held, for a number of yields.
    private func settles() async -> Bool {
        for _ in 0..<3 {
            let turned = Mutex(false)
            Task { @MainActor in turned.withLock { $0 = true } }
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
    /// A clock whose time can be controlled in a deterministic manner.
    ///
    /// Constructs and returns a ``TestClock``
    ///
    /// > Important: Due to [a bug in Swift <6](https://github.com/apple/swift/issues/61645), this
    /// > static value cannot be used in an existential context:
    /// >
    /// > ```swift
    /// > let clock: any Clock<Duration> = .test  // 🛑
    /// > ```
    /// >
    /// > To work around this bug, construct a test clock directly:
    /// >
    /// > ```swift
    /// > let clock: any Clock<Duration> = TestClock()  // ✅
    /// > ```
    public static var test: Self {
        TestClock()
    }
}
