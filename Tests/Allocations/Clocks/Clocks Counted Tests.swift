#if (os(macOS) || os(Linux)) && !DEBUG
    import Benchmark
    import Clocks
    import Testing

    extension Allocations {
        // WHY: the clock stands on an `ImmediateClock`, a class whose instant every copy shares.
        @Test
        func `UnimplementedClock(name:) by hand`() {
            Self.record("UnimplementedClock.init(name:)", expected: 1) {
                Benchmark.consume(UnimplementedClock<Swift.Duration>(name: "Clock"))
            }
        }

        // WHY: the compiler refuses the generated call of a static member of `Clock`; each makes one clock.
        @Test
        func `immediate by hand`() {
            Self.record("_Concurrency::Clock.immediate", expected: 1) {
                Benchmark.consume(ImmediateClock<Swift.Duration>.immediate)
            }
        }

        @Test
        func `test by hand`() {
            Self.record("_Concurrency::Clock.test", expected: 1) {
                Benchmark.consume(TestClock<Swift.Duration>.test)
            }
        }

        @Test
        func `unimplemented by hand`() {
            Self.record("_Concurrency::Clock.unimplemented(fileID:filePath:line:column:)", expected: 1) {
                Benchmark.consume(UnimplementedClock<Swift.Duration>.unimplemented())
            }
        }
    }
#endif
