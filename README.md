# pointfreeco-swift-clocks

The API of Point-Free's [swift-clocks](https://github.com/pointfreeco/swift-clocks) 1.1.1, over rule.codes' [clock](https://github.com/rule-codes/clock). This package and the rule.codes packages it links are under AGPL 3.0 only (`LICENSE.md`); a commercial licence is sold at https://rule.codes.

Code that is written against Point-Free's library builds against this one by changing the package it names. The module is still `Clocks`, and Point-Free's own tests pass against it.

| Point-Free's name | What gives it here |
|---|---|
| `TestClock<Duration>`, `.test` | a wrapper that holds a `Clock.Test.Suspensions` of rule.codes' clock: the waiting and waking of `Clock.Test`, for any instant, so for every duration. It keeps the sleeps and their order, wakes each on its actor and withdraws a cancelled one. The wrapper holds what is Point-Free's choice: `now`, as Point-Free's API shows it; a sleep from anywhere, for which it gives each sleep an actor and a task; the yields around every step; a sleep until exactly `now`, which waits for the next advance |
| `TestClock.run(timeout:)` | the wrapper: it advances sleep by sleep, and at the time limit it cancels the sleeps and reports Point-Free's issue. rule.codes' `Clock.Test.run()` has no time limit |
| `SuspensionError` | Point-Free's type: its name is what a failing test prints. rule.codes' `Clock.Test.Suspension.Error` prints as `Error` |
| `ImmediateClock<Duration>`, `.immediate` | Point-Free's code: it is generic over the duration and moves to every deadline, also an earlier one. rule.codes' `Clock.Immediate` counts in `Swift.Duration` and never moves backwards, by its own law |
| `AnyClock<Duration>` | a wrapper that holds a `Clock.Any`. It reads the instant as an offset from the moment of erasure, and it takes a clock that is not a `Clock.Nonsending` through an adapter |
| `UnimplementedClock<Duration>`, `.unimplemented()` | Point-Free's code, over `AnyClock` and `ImmediateClock`: it reports an issue and goes on. rule.codes' `Clock.Unimplemented` stops the program instead, by its own law |
| `Clock.timer(interval:tolerance:)` | Point-Free's code, which is Apple's `AsyncTimerSequence` of swift-async-algorithms: rule.codes has no repeating timer sequence |
| `EnvironmentValues.continuousClock`, `.suspendingClock` | Point-Free's code: rule.codes has no SwiftUI environment values |

```swift
.package(url: "https://github.com/rule-forks/pointfreeco-swift-clocks", branch: "main")

.product(name: "Clocks", package: "pointfreeco-swift-clocks")
```

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for macOS, iOS, tvOS, watchOS and visionOS 27.

The fork's own tests, in `Fork Tests`, cover what Point-Free's tests do not reach: a clock of a duration that is not `Swift.Duration`, a sleep until exactly `now`, and two advances at the same time.

No rule.codes package depends on this one.

## License

The names, documentation and the code marked above as Point-Free's are Point-Free's, under the MIT licence in `LICENSE`. The timer sequence is Apple's, under the Apache 2.0 licence its file names. This package's own code is under AGPL 3.0 only, in `LICENSE.md`.
