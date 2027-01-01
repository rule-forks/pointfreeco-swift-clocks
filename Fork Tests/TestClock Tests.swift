import Clocks
import ConcurrencyExtras
import IssueReporting
import Standard_Library_Extensions_Test_Support
import Synchronization
import Testing

/// What Point-Free's own tests do not reach, and the fork gives as Point-Free's library does.
///
/// A task may start late, so no test counts on a sleep having begun: each advances until what it waits for is there,
/// and the time limit ends a test whose sleep never wakes.
@Suite(.hang)
struct `TestClock Tests` {
    @Test
    func `a run whose sleeps never end is stopped by its watchdog`() async throws {
        let clock = TestClock()
        let task = Task {
            while true {
                try await clock.sleep(for: .seconds(1))
            }
        }
        var registered = false
        while !registered {
            do {
                try await clock.checkSuspension()
            } catch {
                registered = true
            }
        }
        await expectReportsIssue {
            await clock.run(timeout: .seconds(60), watchdog: ImmediateClock())
        } matching: {
            $0.description.contains("Expected all sleeps to finish")
        }
        await #expect(throws: CancellationError.self) { try await task.value }
    }

    @Test
    func `a test clock of a duration that is not Swift.Duration wakes its sleeps in order`() async throws {
        typealias Instant = TestClock<Ticks>.Instant
        let clock = TestClock<Ticks>()
        // SAFETY: the woken tasks append from any thread and the order is what is tested; an atomic holds no list.
        let woken = Mutex<[Int]>([])
        let tasks = [3, 1, 2].map { count in
            Task {
                try await clock.sleep(until: Instant(offset: Ticks(count)))
                woken.withLock { $0.append(count) }
            }
        }
        for count in 1...3 {
            while woken.withLock({ $0.count }) < count {
                await clock.advance(to: Instant(offset: Ticks(count)))
            }
        }
        for task in tasks { try await task.value }

        #expect(woken.withLock { $0 } == [1, 2, 3])
        #expect(clock.now == Instant(offset: Ticks(3)))
        try await clock.checkSuspension()
    }

    @Test
    func `a timer runs on a test clock of a duration that is not Swift.Duration`() async {
        let clock = TestClock<Ticks>()
        let ticks = Atomic(0)
        let task = Task {
            var count = 0
            for await _ in clock.timer(interval: Ticks(1)).prefix(3) {
                count += 1
            }
            ticks.store(count, ordering: .sequentiallyConsistent)
        }
        while ticks.load(ordering: .sequentiallyConsistent) == 0 {
            await clock.run(timeout: .seconds(30))
        }
        await task.value
        let counted = ticks.load(ordering: .sequentiallyConsistent)
        #expect(counted == 3)
    }

    @Test
    func `a sleep until exactly now waits for the next advance`() async throws {
        let clock = TestClock()
        await clock.advance(by: .seconds(1))
        let finished = Atomic(false)
        let task = Task {
            try await clock.sleep(until: TestClock<Duration>.Instant(offset: .seconds(1)))
            finished.store(true, ordering: .sequentiallyConsistent)
        }

        await #expect(throws: SuspensionError.self) {
            while true {
                try await clock.checkSuspension()
                await Task.yield()
            }
        }
        let early = finished.load(ordering: .sequentiallyConsistent)
        #expect(!early)
        let error = await #expect(throws: SuspensionError.self) {
            try await clock.checkSuspension()
        }
        #expect(error.map { "\($0)" } == "SuspensionError()")

        await clock.advance()
        try await task.value
        let woke = finished.load(ordering: .sequentiallyConsistent)
        #expect(woke)
        #expect(clock.now == TestClock<Duration>.Instant(offset: .seconds(1)))
    }

    @Test
    func `a sleep until an instant before now returns at once`() async throws {
        let clock = TestClock()
        await clock.advance(by: .seconds(2))
        try await clock.sleep(until: TestClock<Duration>.Instant(offset: .seconds(1)))
        try await clock.checkSuspension()
    }

    @Test
    func `an advance to an instant before now moves nothing`() async {
        let clock = TestClock()
        await clock.advance(by: .seconds(2))
        await clock.advance(to: TestClock<Duration>.Instant(offset: .seconds(1)))
        await clock.advance(by: .seconds(-1))
        #expect(clock.now == TestClock<Duration>.Instant(offset: .seconds(2)))
    }

    // ConcurrencyExtras declares `withMainSerialExecutor` on these platforms only.
    #if !os(WASI) && !os(Windows) && !os(Android)
        @Test
        func `a sleep that ends lets its task go on before the next one of the same instant wakes`() async throws {
            try await withMainSerialExecutor {
                let clock = TestClock()
                // SAFETY: the woken tasks append and the order is what is tested; an atomic holds no list.
                let woken = Mutex<[String]>([])
                let first = Task {
                    try await clock.sleep(for: .seconds(1))
                    woken.withLock { $0.append("first") }
                    for _ in 0..<3 { await Task.yield() }
                    woken.withLock { $0.append("first, a few turns later") }
                }
                let second = Task {
                    try await clock.sleep(for: .seconds(1))
                    woken.withLock { $0.append("second") }
                }
                await clock.advance(by: .seconds(1))
                try await first.value
                try await second.value

                #expect(woken.withLock { $0 } == ["first", "first, a few turns later", "second"])
            }
        }
    #endif

    @Test
    func `two advances at the same time wake every sleep and do not stop the program`() async throws {
        typealias Instant = TestClock<Duration>.Instant
        for _ in 0..<5 {
            let clock = TestClock()
            let woken = Atomic(0)
            let tasks = (1...5).map { seconds in
                Task {
                    try await clock.sleep(until: Instant(offset: .seconds(seconds)))
                    woken.add(1, ordering: .sequentiallyConsistent)
                }
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await clock.advance(to: Instant(offset: .seconds(5))) }
                group.addTask { await clock.advance(to: Instant(offset: .seconds(3))) }
            }
            while woken.load(ordering: .sequentiallyConsistent) < 5 {
                await clock.advance(to: Instant(offset: .seconds(5)))
            }
            for task in tasks { try await task.value }
            try await clock.checkSuspension()
        }
    }
}
