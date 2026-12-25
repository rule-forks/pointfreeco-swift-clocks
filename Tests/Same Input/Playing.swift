import Clocks
import ConcurrencyExtras
import IssueReporting

/// One plan played on one clock. What it gives is every wake in its order, every error, every issue and `now` after
/// each step.
enum Playing {
    /// What only a test clock does.
    struct Driving<C: Clock> {
        let advance: (C.Duration?) async -> Void
        let advanceTo: (C.Instant) async -> Void
        let run: (Swift.Duration) async -> Void
        let check: () async throws -> Void
        let resolution: (C.Duration) -> Void
    }

    static func test(_ plan: Plan) throws -> String {
        try waited { @MainActor in
            let clock = TestClock()
            return await play(plan, on: clock, unit: .milliseconds(10), driving: driving(clock, clock))
        }
    }

    static func erasedTest(_ plan: Plan) throws -> String {
        try waited { @MainActor in
            let clock = TestClock()
            let erased = AnyClock(clock)
            return await play(plan, on: erased, unit: .milliseconds(10), driving: driving(clock, erased))
        }
    }

    static func immediate(_ plan: Plan) throws -> String {
        try waited { @MainActor in await play(plan, on: ImmediateClock(), unit: .milliseconds(10), driving: nil) }
    }

    static func erasedImmediate(_ plan: Plan) throws -> String {
        try waited { @MainActor in await play(plan, on: AnyClock(ImmediateClock()), unit: .milliseconds(10), driving: nil) }
    }

    static func unimplemented(_ plan: Plan) throws -> String {
        try waited { @MainActor in
            await play(plan, on: UnimplementedClock(ImmediateClock(), name: "planned"), unit: .milliseconds(10), driving: nil)
        }
    }

    /// The driving of a test clock, with the instants of the clock the tasks sleep on: the test clock itself or the
    /// erased one over it, whose instants count from the same start.
    private static func driving<C: Clock<Swift.Duration>>(_ clock: TestClock<Swift.Duration>, _ slept: C) -> Driving<C> {
        let (start, begun) = (slept.now, clock.now)
        return Driving(
            advance: { duration in
                if let duration { await clock.advance(by: duration) } else { await clock.advance() }
            },
            advanceTo: { instant in await clock.advance(to: begun.advanced(by: start.duration(to: instant))) },
            run: { limit in await clock.run(timeout: limit) },
            check: { try await clock.checkSuspension() },
            resolution: { clock.minimumResolution = $0 }
        )
    }

    @MainActor
    private static func play<C: Clock<Swift.Duration>>(
        _ plan: Plan,
        on clock: C,
        unit: Swift.Duration,
        driving: Driving<C>?
    ) async -> String {
        let log = LockIsolated<[String]>([])
        let reporter = Recorder(log: log)
        return await withIssueReporters([reporter]) {
            await rows(plan, on: clock, unit: unit, driving: driving, log: log)
        }
    }

    @MainActor
    private static func rows<C: Clock<Swift.Duration>>(
        _ plan: Plan,
        on clock: C,
        unit: Swift.Duration,
        driving: Driving<C>?,
        log: LockIsolated<[String]>
    ) async -> String {
        let start = clock.now
        let tasks = LockIsolated<[Int: Task<Void, Never>]>([:])
        func now() -> String { "now \(start.duration(to: clock.now))" }
        func note(_ line: String) { log.withValue { $0.append(line) } }

        func begin(_ index: Int) {
            guard tasks.value[index] == nil else { return }
            let sleeper = plan.sleepers[index]
            let task = Task { @MainActor in
                for (number, sleep) in sleeper.sleeps.enumerated() {
                    do {
                        switch sleep {
                        case .at(let time):
                            try await clock.sleep(until: start.advanced(by: unit * time), tolerance: nil)

                        case .after(let time):
                            try await clock.sleep(until: clock.now.advanced(by: unit * time), tolerance: nil)
                        }
                    } catch {
                        note("task \(index) sleep \(number) threw \(error), \(now())")
                        return
                    }
                    note("task \(index) sleep \(number) woke, \(now())")
                    if number == 0, let other = sleeper.cancels { tasks.value[other]?.cancel() }
                }
            }
            tasks.withValue { $0[index] = task }
        }

        /// Lets every task go as far as it can before the next call.
        func settle() async {
            for _ in 0..<60 { await Task.yield() }
        }

        for step in plan.steps {
            note("\(step)")
            switch step {
            case .start(let index):
                begin(index)

            case .cancel(let index):
                tasks.value[index]?.cancel()

            case .advance:
                await driving?.advance(nil)

            case .advanceBy(let time):
                await driving?.advance(unit * time)

            case .advanceTo(let time):
                await driving?.advanceTo(start.advanced(by: unit * time))

            case .run:
                await driving?.run(.seconds(5))

            case .check:
                do {
                    try await driving?.check()
                } catch {
                    note("check threw \(error)")
                }

            case .resolution(let time):
                driving?.resolution(unit * time)
            }
            await settle()
            note("\(now()), resolution \(clock.minimumResolution)")
        }

        if plan.endless, let driving {
            let endless = Task { @MainActor in
                while true {
                    do { try await clock.sleep(until: clock.now.advanced(by: unit), tolerance: nil) } catch {
                        return "the endless task threw \(error)"
                    }
                }
            }
            await settle()
            // How far the run gets is a matter of the machine, so `now` is not told after it, and what the task threw
            // is told after the run: which of the two comes first is a matter of the machine too.
            await driving.run(.milliseconds(100))
            endless.cancel()
            note(await endless.value)
        }

        for (_, task) in tasks.value.sorted(by: { $0.key < $1.key }) { task.cancel() }
        await settle()
        return log.value.joined(separator: "\n")
    }

    private struct Recorder: IssueReporter {
        let log: LockIsolated<[String]>

        func reportIssue(
            _ message: @autoclosure () -> String?,
            severity: IssueSeverity,
            fileID: StaticString,
            filePath: StaticString,
            line: UInt,
            column: UInt
        ) {
            let said = message() ?? ""
            log.withValue { $0.append("issue \(severity): \(said)") }
        }
    }
}
