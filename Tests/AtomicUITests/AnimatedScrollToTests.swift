#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Rows: View {
    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                Button("jump") { proxy.scrollTo(50, anchor: .top) }
                Button("glide") { withAnimation(.linear(duration: 1)) { proxy.scrollTo(50, anchor: .top) } }
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(0..<100, id: \.self) { index in
                            Text("row \(index)").frame(height: 20)
                        }
                    }
                }
                .frame(height: 100)
            }
        }
    }
}

@MainActor @Suite(.serialized) struct AnimatedScrollToTests {
    private final class Clock {
        var now = 10.0
    }

    private func screen(_ clock: Clock) -> Screen<Rows> {
        let screen = Screen(Rows(), width: 200, height: 160)
        screen.hosting.animationClock = { clock.now }
        screen.settle()
        return screen
    }

    private func top(of string: String, in screen: Screen<Rows>) -> Double? {
        screen.texts.first { $0.string == string }?.y
    }

    @Test func withoutAnimationItJumps() throws {
        let screen = screen(Clock())
        let first = try #require(top(of: "row 0", in: screen))
        try screen.click("jump")
        #expect(abs(try #require(top(of: "row 50", in: screen)) - first) < 1)
    }

    @Test func withAnimationItGlidesThere() throws {
        let clock = Clock()
        let screen = screen(clock)
        let first = try #require(top(of: "row 0", in: screen))
        try screen.click("glide")
        // Half way there, rows from the middle of the way are what is seen.
        clock.now += 0.5
        screen.settle()
        #expect(screen.strings.contains("row 25"))
        #expect(!screen.strings.contains("row 50"))
        clock.now += 1
        screen.settle()
        #expect(abs(try #require(top(of: "row 50", in: screen)) - first) < 1)
    }
}
#endif
