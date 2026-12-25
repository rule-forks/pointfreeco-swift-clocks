import Clocks
import ConcurrencyExtras
import Foundation

// Every job of both libraries runs on the main thread in the order it was made, so which sleep wakes first is decided
// by the clock and not by the machine. Point-Free's own tests use the same switch.
uncheckedUseMainSerialExecutor = true

// The main thread serves the main queue, where those jobs run, so the plans are played from a thread of their own.
Thread.detachNewThread {
    Same(
        make: Plan.init,
        show: \.text,
        causes: Plan.causes,
        operations: [
            ("run a test clock", { try Playing.test($0) }),
            ("run an erased test clock", { try Playing.erasedTest($0) }),
            ("run an immediate clock", { try Playing.immediate($0) }),
            ("run an erased immediate clock", { try Playing.erasedImmediate($0) }),
            ("run an unimplemented clock", { try Playing.unimplemented($0) }),
        ]
    ).run()
    exit(0)
}
dispatchMain()
