import Clocks
import Synchronization
import Testing

/// What Point-Free's own tests do not reach, and the fork gives as Point-Free's library does.
@Suite(.timeLimit(.minutes(1)))
struct `TestClock Tests` {
    @Test
    func `a test clock of a duration that is not Swift.Duration wakes its sleeps in order`() async throws {
        let clock = TestClock<Ticks>()
        let woken = Mutex<[Int]>([])
        let tasks = [3, 1, 2].map { count in
            Task {
                try await clock.sleep(until: clock.now.advanced(by: Ticks(count)))
                woken.withLock { $0.append(count) }
            }
        }
        while woken.withLock({ $0.isEmpty }) {
            await clock.advance(by: Ticks(1))
        }
        await clock.advance(to: TestClock<Ticks>.Instant(offset: Ticks(3)))
        for task in tasks { try await task.value }

        #expect(woken.withLock { $0 } == [1, 2, 3])
        #expect(clock.now == TestClock<Ticks>.Instant(offset: Ticks(3)))
        try await clock.checkSuspension()
    }

    @Test
    func `a timer runs on a test clock of a duration that is not Swift.Duration`() async {
        let clock = TestClock<Ticks>()
        let started = Mutex(false)
        let task = Task {
            started.withLock { $0 = true }
            var ticks = 0
            for await _ in clock.timer(interval: Ticks(1)).prefix(3) {
                ticks += 1
            }
            return ticks
        }
        while !started.withLock({ $0 }) { await Task.yield() }
        await clock.run(timeout: .seconds(30))
        #expect(await task.value == 3)
    }

    @Test
    func `a sleep until exactly now waits for the next advance`() async throws {
        let clock = TestClock()
        await clock.advance(by: .seconds(1))
        let finished = Mutex(false)
        let task = Task {
            try await clock.sleep(until: clock.now)
            finished.withLock { $0 = true }
        }

        await #expect(throws: SuspensionError.self) {
            try await clock.checkSuspension()
        }
        #expect(!finished.withLock { $0 })

        await clock.advance()
        try await task.value
        #expect(finished.withLock { $0 })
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

    @Test
    func `two advances at the same time wake every sleep and do not stop the program`() async throws {
        for _ in 0..<50 {
            let clock = TestClock()
            let tasks = (1...5).map { seconds in
                Task { try await clock.sleep(for: .seconds(seconds)) }
            }
            await withTaskGroup(of: Void.self) { group in
                group.addTask { await clock.advance(to: TestClock<Duration>.Instant(offset: .seconds(5))) }
                group.addTask { await clock.advance(to: TestClock<Duration>.Instant(offset: .seconds(3))) }
            }
            await clock.advance(to: TestClock<Duration>.Instant(offset: .seconds(5)))
            for task in tasks { try await task.value }
            try await clock.checkSuspension()
        }
    }
}
