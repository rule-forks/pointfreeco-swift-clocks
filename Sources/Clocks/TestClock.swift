public import Clock_Concurrency
import ConcurrencyExtras
import IssueReporting
import Synchronization
import Tagged
import Time

/// A clock whose time a test moves: rule.codes' `Clock.Test`, read as offsets.
///
/// The documentation of Point-Free's `TestClock` holds for it, but for two things. A sleep until exactly `now`
/// returns at once, as every sleep of `Clock.Test` whose deadline is not after `now`. And only a clock of
/// `Swift.Duration` can be made.
///
/// `Clock.Test` resumes a sleeper on the actor it slept from and takes no sleep from outside an actor. Point-Free's
/// clock sleeps from anywhere, so each sleep here waits on an actor of the clock's own, in a task of its own, and
/// the clock yields around every step as Point-Free's does, for the work that a sleep wakes.
public final class TestClock<Duration: DurationProtocol & Hashable>: Sendable {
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

    private let base: Clock::Clock.Test
    private let sleeper = Sleeper()
    private let sleeps = Mutex(Sleeps())

    public init(now: Instant) where Duration == Swift.Duration {
        self.base = Clock::Clock.Test(now: Self.origin.advanced(by: now.offset))
    }
}

/// The error ``TestClock/checkSuspension()`` throws while a sleep is pending.
public typealias SuspensionError = Clock::Clock.Test.Suspension.Error

extension TestClock {
    /// The actor every sleep of the clock waits on, since `Clock.Test` takes no sleep from outside an actor.
    private actor Sleeper {
        func sleep(
            on clock: Clock::Clock.Test,
            until deadline: Clock::Clock.Test.Instant,
            tolerance: Swift.Duration?
        ) async throws {
            try await clock.sleep(until: deadline, tolerance: tolerance)
        }
    }

    /// The sleeps that have not returned: the deadline of each, for the next step of an advance, and its task, which
    /// the time limit of `run` cancels.
    private struct Sleeps {
        var next: UInt64 = 0
        var pending: [UInt64: (deadline: Instant, task: Task<Void, any Swift.Error>)] = [:]
    }
}

extension TestClock where Duration == Swift.Duration {
    private static var origin: Clock::Clock.Test.Instant {
        .init(Time.Instant(secondsSinceUnixEpoch: 0))
    }

    public convenience init() {
        self.init(now: .init())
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
        try base.checkSuspension()
        // A sleep listed here that `Clock.Test` does not hold is on its way in or out: yield until it is either.
        while !sleeps.withLock({ $0.pending.isEmpty }) {
            await Task.yield()
            try base.checkSuspension()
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
        while true {
            await Task.megaYield()
            guard deadline >= self.now else { break }
            guard
                let next = sleeps.withLock({ $0.pending.values.map(\.deadline).min() }),
                next <= deadline
            else {
                await base.advance(to: Self.origin.advanced(by: deadline.offset))
                break
            }
            // A sleep that was woken and has not returned yet is still listed, at or before `now`: nothing to do
            // for it but to yield.
            if next >= self.now {
                await base.advance(to: Self.origin.advanced(by: next.offset))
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
                    let tasks = self.sleeps.withLock { sleeps in
                        defer { sleeps.pending.removeAll() }
                        return sleeps.pending.values.map(\.task)
                    }
                    for task in tasks {
                        task.cancel()
                    }
                    throw CancellationError()
                }
                group.addTask {
                    await Task.megaYield()
                    while let deadline = self.sleeps.withLock({ $0.pending.values.map(\.deadline).min() }) {
                        try Task.checkCancellation()
                        await self.advance(to: deadline)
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

extension TestClock: _Concurrency::Clock where Duration == Swift.Duration {
    public var now: Instant {
        Instant(offset: Self.origin.duration(to: base.now))
    }

    public var minimumResolution: Duration {
        get { base.minimumResolution }
        set { base.minimumResolution = newValue }
    }

    public func sleep(until deadline: Instant, tolerance: Duration? = nil) async throws {
        try Task.checkCancellation()
        let target = Self.origin.advanced(by: deadline.offset)
        let (id, task) = sleeps.withLock { [base, sleeper] sleeps in
            let id = sleeps.next
            sleeps.next &+= 1
            let task = Task {
                try await sleeper.sleep(on: base, until: target, tolerance: tolerance)
            }
            sleeps.pending[id] = (deadline: deadline, task: task)
            return (id, task)
        }
        defer { sleeps.withLock { $0.pending[id] = nil } }
        try await withTaskCancellationHandler {
            try await task.value
        } onCancel: {
            task.cancel()
            sleeps.withLock { $0.pending[id] = nil }
        }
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
