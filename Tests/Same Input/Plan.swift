/// Tasks that sleep, and the rows of calls that move the clock.
struct Plan {
    enum Deadline {
        /// An instant counted from the start of the plan, also one in the past.
        case at(Int)
        /// A duration counted from the moment the sleep begins, also a negative one.
        case after(Int)
    }

    struct Sleeper {
        var sleeps: [Deadline]
        /// The task that this one cancels when its first sleep ends.
        var cancels: Int?
    }

    enum Step {
        case start(Int)
        case cancel(Int)
        case advance
        case advanceBy(Int)
        case advanceTo(Int)
        case run
        case check
        case resolution(Int)
    }

    var sleepers: [Sleeper]
    var steps: [Step]
    /// A last task sleeps again and again, and a last `run` with a short time limit meets it.
    var endless: Bool

    /// Deadlines come from few values, so that equal ones are common.
    static func time(_ random: inout Random) -> Int {
        random.chance(70) ? random.number(-1...4) : random.number(-3...9)
    }

    init(_ random: inout Random) {
        var sleepers: [Sleeper] = []
        let count = random.number(1...6)
        for _ in 0..<count {
            var sleeps: [Deadline] = []
            for _ in 0..<(random.chance(70) ? 1 : random.number(2...4)) {
                sleeps.append(random.chance(50) ? .at(Self.time(&random)) : .after(Self.time(&random)))
            }
            sleepers.append(Sleeper(sleeps: sleeps, cancels: random.chance(8) ? random.number(0...(count - 1)) : nil))
        }

        var steps: [Step] = []
        var waiting = Array(0..<count)
        for _ in 0..<random.number(3...14) {
            let choice = random.number(1...100)
            if choice <= 30, !waiting.isEmpty {
                steps.append(.start(waiting.removeFirst()))
            } else if choice <= 38 {
                steps.append(.cancel(random.number(0...(count - 1))))
            } else if choice <= 42 {
                steps.append(.advance)
            } else if choice <= 62 {
                steps.append(.advanceBy(Self.time(&random)))
            } else if choice <= 77 {
                steps.append(.advanceTo(Self.time(&random)))
            } else if choice <= 85 {
                steps.append(.run)
            } else if choice <= 97 {
                steps.append(.check)
            } else {
                steps.append(.resolution(random.number(0...3)))
            }
        }
        // A sleeper no step starts is started first, or most plans would hold few sleeps.
        steps.insert(contentsOf: waiting.map(Step.start), at: random.number(0...steps.count))

        self.sleepers = sleepers
        self.steps = steps
        self.endless = random.chance(1)
    }

    var text: String {
        let tasks = sleepers.enumerated().map { index, sleeper in
            "task \(index): \(sleeper.sleeps.map { "\($0)" }.joined(separator: ", "))"
                + (sleeper.cancels.map { ", then cancels \($0)" } ?? "")
        }
        return (tasks + steps.map { "\($0)" } + (endless ? ["an endless task, then run with a time limit"] : []))
            .joined(separator: "\n")
    }
}
