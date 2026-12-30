# pointfreeco-swift-clocks

A fork of [pointfreeco/swift-clocks](https://github.com/pointfreeco/swift-clocks) 1.1.2: its API over rule.codes' packages. Not affiliated with pointfreeco.

The original is the work of pointfreeco, under the MIT licence, and is available at the link above. Its code in this fork keeps that licence and its notice (`LICENSE-MIT`). A part of it is under the Apache 2.0 licence (`LICENSE-APACHE`). rule.codes' own code is under the AGPL 3.0 only, so the package as a whole is under the AGPL 3.0 (`LICENSE`), or under the [commercial licence](https://rule.codes/licence), which is not on sale yet.

The API of Point-Free's [swift-clocks](https://github.com/pointfreeco/swift-clocks) 1.1.2, over rule.codes' [clock](https://github.com/rule-codes/clock).

Code that is written against Point-Free's library builds against this one when its manifest changes the lines below. The module is still `Clocks`.

| Point-Free's name | What gives it here |
|---|---|
| `TestClock<Duration>`, `.test` | a wrapper that holds a `Clock.Test.Suspensions` of rule.codes' clock: the waiting and waking of `Clock.Test`, for any instant, so for every duration. It keeps the sleeps and their order, wakes each on its actor and withdraws a cancelled one. The wrapper holds what is Point-Free's choice: `now`, as Point-Free's API shows it; a sleep from anywhere, for which it gives each sleep an actor and a task; the yields around every step; a sleep until exactly `now`, which waits for the next advance |
| `TestClock.run(timeout:)` | the wrapper: it advances sleep by sleep, and at the time limit it cancels the sleeps and reports Point-Free's issue. rule.codes' `Clock.Test.run()` has no time limit |
| `SuspensionError` | Point-Free's type: its name is what a failing test prints. rule.codes' `Clock.Test.Suspension.Error` prints as `Error` |
| `ImmediateClock<Duration>`, `.immediate` | Point-Free's code: it is generic over the duration and moves to every deadline, also an earlier one. rule.codes' `Clock.Immediate` counts in `Swift.Duration` and never moves backwards, by its own law |
| `AnyClock<Duration>` | a wrapper that holds a `Clock.Any`, which takes any Swift clock. It reads the instant as an offset from the moment of erasure |
| `UnimplementedClock<Duration>`, `.unimplemented()` | Point-Free's code, over `AnyClock` and `ImmediateClock`: it reports an issue and goes on. rule.codes' `Clock.Unimplemented` stops the program instead, by its own law |
| `Clock.timer(interval:tolerance:)` | Point-Free's code, which is Apple's `AsyncTimerSequence` of swift-async-algorithms: rule.codes has no repeating timer sequence |
| `EnvironmentValues.continuousClock`, `.suspendingClock` | Point-Free's code: rule.codes has no SwiftUI environment values |

```swift
// Point-Free's package
.package(url: "https://github.com/pointfreeco/swift-clocks", from: "1.1.2")
.product(name: "Clocks", package: "swift-clocks")

// This fork
.package(url: "https://github.com/rule-forks/pointfreeco-swift-clocks", branch: "main")
.product(name: "Clocks", package: "pointfreeco-swift-clocks")
```

On Apple platforms the manifest also declares at least version 27 for each platform it builds for, because this package does:

```swift
platforms: [.macOS("27.0"), .iOS("27.0")]
```

SwiftPM names a package by the last part of its URL, so the `package:` name changes in every product the manifest takes from it. Where another dependency still takes `https://github.com/pointfreeco/swift-clocks`, the root package also sets a mirror, and SwiftPM fetches this fork in its place. SwiftPM matches the address as the other dependency writes it, with or without `.git` at the end, so set the line that fits, or both:

```sh
swift package config set-mirror --original https://github.com/pointfreeco/swift-clocks --mirror https://github.com/rule-forks/pointfreeco-swift-clocks
swift package config set-mirror --original https://github.com/pointfreeco/swift-clocks.git --mirror https://github.com/rule-forks/pointfreeco-swift-clocks
```

A dependency that names a version of the upstream then takes this fork's `main` as well, because the root package names that branch. A `Package.resolved` that already pins Point-Free's package is deleted first: SwiftPM cannot check out that revision from this fork. A scratch package on Linux with Swift 6.4.4 proved these lines on 23 December 2026: with the mirror it builds and runs, and without it SwiftPM refuses two packages with the same modules.

On Apple platforms a mirror helps only where the package that takes the original declares version 27 too: SwiftPM refuses a package that depends on one with a higher minimum version than its own. Most libraries declare a lower one, and such a library needs a fork of its own before it can stand beside this one there. Linux has no such limit.

Name the branch `main`: there are no version tags until rule.codes' packages have theirs. It builds with Swift 6.4 for Linux and for macOS, iOS, tvOS, watchOS and visionOS 27.

One of Point-Free's tests, `testRunWithTimeout`, can fail on a busy machine, here and against Point-Free's own 1.1.2: `run` must guess when woken work will sleep again. Point-Free's next version ends the guess, and this fork follows when it is tagged ([issue 1](https://github.com/rule-forks/pointfreeco-swift-clocks/issues/1)). Until then this fork guesses with more care: before `run` ends, it waits for the main actor's turn. In the same steps as that test under load on Linux (25 December 2026), `run` guessed wrong in 0 of 980 rounds here, in 6 of 980 without the wait and in 9 of 980 with Point-Free's 1.1.2. The wait costs about a fifth more allocations in a program that calls `run` (752,319 against 614,158 in `rule codes fork eval`); without it the two allocate alike.

On a heavily loaded Linux machine, others of Point-Free's tests can hang or fail too, here and against 1.1.2, because they advance or check the clock before their unstructured task has started to sleep: `testAdvance`, `testAdvanceWithReentrantUnitsOfWork`, `testCheckScheduledWork`, `testRunMultipleUnitsOfWork`, `testCancellationRemovesScheduledItem` and `testRunWithReentrantUnitsOfWork`. Measured on 24 December 2026, Swift 6.4.4, 4 cores, the two built test runners side by side:

| Copies at once | This fork: runs that hung or failed | Point-Free's 1.1.2 |
|---|---|---|
| 1 | 0 of 100 | 0 of 100 |
| 8 | 0 of 800 | 3 of 800 |
| 16 | 17 of 1600 | 24 of 1600 |

The fork's own tests, in `Fork Tests`, cover what Point-Free's tests do not reach: a clock of a duration that is not `Swift.Duration`, a sleep until exactly `now`, and two advances at the same time.

No rule.codes package depends on this one.

## What differs from swift-clocks 1.1.2

`rule codes fork input` gives both packages the same plans of sleeping tasks and calls on each clock, made from a seed by `Tests/Same Input`, and finds this difference and no other:

- input `a sleep cancelled during a run`: `TestClock.run` here advances to the earliest sleep, one after the other. Point-Free's advances to the first sleep of its list, which is not always the earliest; where that sleep is then cancelled during the run, its time still ends at that sleep's instant, and here at the last sleep that woke.

## Notice

The names, documentation and the code marked above as Point-Free's are Point-Free's, under the MIT licence in `LICENSE-MIT`. The timer sequence, `Sources/Clocks/Internal/_AsyncTimerSequence.swift`, is Apple's, under the Apache 2.0 licence with the Runtime Library Exception in `LICENSE-APACHE`. Its header says that rule.codes changed it. Each file that comes from the upstream keeps its header.

## License

- rule.codes' own code: the AGPL 3.0 only (`LICENSE`), or the [commercial licence](https://rule.codes/licence), which is not on sale yet.
- The original's code: the MIT licence (`LICENSE-MIT`).
- A part of the original: the Apache 2.0 licence (`LICENSE-APACHE`).
