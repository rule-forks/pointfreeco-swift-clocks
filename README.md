# pointfreeco-swift-clocks

The API of Point-Free's [swift-clocks](https://github.com/pointfreeco/swift-clocks) 1.1.1, over rule.codes' [clock](https://github.com/rule-codes/clock). This package and the rule.codes packages it links are under AGPL 3.0 only (`LICENSE.md`); a commercial licence is sold at https://rule.codes.

Code that is written against Point-Free's library builds against this one by changing the package it names, but for a `TestClock` of a duration other than `Swift.Duration` (see below). The module is still `Clocks`, and Point-Free's own tests pass against it.

| Point-Free's name | What gives it here |
|---|---|
| `TestClock<Duration>`, `.test` | a wrapper that holds a `Clock.Test` of rule.codes' clock. `Clock.Test` keeps the time, the sleeps and their order, and wakes them. The wrapper converts Point-Free's instant, an offset, at its edge. `Clock.Test` takes no sleep from outside an actor, so the wrapper gives each sleep an actor and a task, and keeps a list of the sleeps that have not returned. clock gains nothing: a sleep from anywhere, the yields around every step and the time limit of `run` are Point-Free's choices |
| `TestClock.run(timeout:)` | the wrapper: from its list it advances the `Clock.Test` sleep by sleep, and at the time limit it cancels the sleeps and reports Point-Free's issue. `Clock.Test.run()` has no time limit |
| `SuspensionError` | `Clock.Test.Suspension.Error`, by a type alias |
| `ImmediateClock<Duration>`, `.immediate` | Point-Free's code: it is generic over the duration and can move backwards. rule.codes' `Clock.Immediate` counts in `Swift.Duration` and never moves backwards |
| `AnyClock<Duration>` | a wrapper that holds a `Clock.Any`. It reads the instant as an offset from the moment of erasure, and it takes a clock that is not a `Clock.Nonsending` through an adapter |
| `UnimplementedClock<Duration>`, `.unimplemented()` | Point-Free's code, over `AnyClock` and `ImmediateClock`: it reports an issue and goes on. rule.codes' `Clock.Unimplemented` stops the program instead, by its own law |
| `Clock.timer(interval:tolerance:)` | Point-Free's code, which is Apple's `AsyncTimerSequence` of swift-async-algorithms: rule.codes has no repeating timer sequence |
| `EnvironmentValues.continuousClock`, `.suspendingClock` | Point-Free's code: rule.codes has no SwiftUI environment values |

```swift
.package(url: "https://github.com/rule-forks/pointfreeco-swift-clocks", branch: "main")

.product(name: "Clocks", package: "pointfreeco-swift-clocks")
```

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for macOS, iOS, tvOS, watchOS and visionOS 27.

## Where it differs

Point-Free's tests do not reach these three.

- `TestClock` is generic over the duration, as Point-Free's is, but only a `TestClock` of `Swift.Duration` can be made and used as a clock. `Clock.Test` counts in `Swift.Duration`, and no conversion exists from another duration. This is an open gap. The other clocks take every duration.
- A `TestClock` sleep until exactly `now` returns at once, as every sleep of `Clock.Test` whose deadline is not after `now`. Point-Free's waits for the next advance.
- Two advances of one `TestClock` at the same time can stop the program, when one moves the clock past the other's target: a `Clock.Test` does not move backwards.

No rule.codes package depends on this one.

## License

The names, documentation and the code marked above as Point-Free's are Point-Free's, under the MIT licence in `LICENSE`. The timer sequence is Apple's, under the Apache 2.0 licence its file names. This package's own code is under AGPL 3.0 only, in `LICENSE.md`.
