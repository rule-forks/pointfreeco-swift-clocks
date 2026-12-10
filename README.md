# pointfreeco-swift-clocks

The API of Point-Free's [swift-clocks](https://github.com/pointfreeco/swift-clocks) 1.1.1, over rule.codes' [clock](https://github.com/rule-codes/clock). This package and the rule.codes packages it links are under AGPL 3.0 only (`LICENSE.md`); a commercial licence is sold at https://rule.codes.

Code that is written against Point-Free's library builds against this one by changing the package it names. The module is still `Clocks`, and Point-Free's own tests pass against it.

| Point-Free's name | What gives it here |
|---|---|
| `TestClock<Duration>`, `.test` | a wrapper that holds a `Clock.Test` of rule.codes' clock. `Clock.Test` keeps the time, the sleeps and their order, and wakes them. The wrapper converts Point-Free's instant, an offset, at its edge. It also gives each sleep an actor, since `Clock.Test` takes no sleep from outside an actor, and it yields around every step, as Point-Free's clock does |
| `TestClock.run(timeout:)` | the wrapper: it advances the `Clock.Test` sleep by sleep. The time limit and the issue it reports are Point-Free's choice; `Clock.Test.run()` has neither |
| `SuspensionError` | `Clock.Test.Suspension.Error`, by a type alias |
| `ImmediateClock<Duration>`, `.immediate` | a wrapper that holds a `Clock.Immediate` and converts the instant at its edge |
| `AnyClock<Duration>` | a wrapper that holds a `Clock.Any`. It reads the instant as an offset from the moment of erasure, and it takes a clock that is not a `Clock.Nonsending` through an adapter |
| `UnimplementedClock<Duration>`, `.unimplemented()` | Point-Free's code, over the two wrappers above: it reports an issue and goes on. rule.codes' `Clock.Unimplemented` stops the program instead, by its own law |
| `Clock.timer(interval:tolerance:)` | Point-Free's code, which is Apple's `AsyncTimerSequence` of swift-async-algorithms: rule.codes has no repeating timer sequence |
| `EnvironmentValues.continuousClock`, `.suspendingClock` | Point-Free's code: rule.codes has no SwiftUI environment values |

```swift
.package(url: "https://github.com/rule-forks/pointfreeco-swift-clocks", branch: "main")

.product(name: "Clocks", package: "pointfreeco-swift-clocks")
```

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for macOS, iOS, tvOS, watchOS and visionOS 27.

## Where it differs

Point-Free's tests do not reach these four, and rule.codes' clock decides them by its own laws.

- `TestClock` and `ImmediateClock` are generic over the duration, as Point-Free's are, but only a clock of `Swift.Duration` can be made and used as a clock. `Clock.Test` and `Clock.Immediate` count in `Swift.Duration`, and no conversion exists from another duration. `AnyClock` and `UnimplementedClock` over a clock of your own take every duration.
- A `TestClock` sleep until exactly `now` returns at once. Point-Free's waits for the next advance.
- An `ImmediateClock` never moves backwards: a sleep until an earlier instant leaves `now` where it is. Point-Free's sets `now` to that instant.
- Two advances of one `TestClock` at the same time can stop the program, when one moves the clock past the other's target: a `Clock.Test` does not move backwards.

No rule.codes package depends on this one.

## License

The names, documentation and the code marked above as Point-Free's are Point-Free's, under the MIT licence in `LICENSE`. The timer sequence is Apple's, under the Apache 2.0 licence its file names. This package's own code is under AGPL 3.0 only, in `LICENSE.md`.
