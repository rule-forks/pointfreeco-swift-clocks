import Clocks
import Standard_Library_Extensions_Test_Support
import Testing

@Suite(.hang)
struct `ImmediateClock Tests` {
    @Test
    func `an immediate clock of a duration that is not Swift.Duration moves to each deadline`() async throws {
        let clock = ImmediateClock<Ticks>()
        try await clock.sleep(until: clock.now.advanced(by: Ticks(4)), tolerance: nil)
        #expect(clock.now == ImmediateClock<Ticks>.Instant(offset: Ticks(4)))
    }

    @Test
    func `a sleep until an earlier instant moves an immediate clock back`() async throws {
        let clock = ImmediateClock<Duration>(now: .init(offset: .seconds(5)))
        try await clock.sleep(until: .init(offset: .seconds(2)), tolerance: nil)
        #expect(clock.now == ImmediateClock<Duration>.Instant(offset: .seconds(2)))
    }

    @Test
    func `the erased and the unimplemented clock take a clock of a duration that is not Swift.Duration`() async throws {
        let clock = AnyClock(ImmediateClock<Ticks>())
        try await clock.sleep(until: clock.now.advanced(by: Ticks(2)))
        #expect(clock.now.duration(to: clock.now) == .zero)
        _ = UnimplementedClock(ImmediateClock<Ticks>(), name: "ticks")
    }
}
