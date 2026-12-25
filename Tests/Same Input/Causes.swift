extension Plan {
    /// The accepted differences, each as the change of a plan that takes its cause away.
    static let causes: [(name: String, without: (Plan) -> Plan)] = [
        // Point-Free's `run` advances to the first sleep of its list, which is not always the earliest one.
        ("a sleep cancelled during a run", { plan in
            guard plan.steps.contains(where: { if case .run = $0 { true } else { false } }) else { return plan }
            var plan = plan
            for index in plan.sleepers.indices { plan.sleepers[index].cancels = nil }
            return plan
        })
    ]
}
