#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class Taps: @unchecked Sendable { var names: [String] = [] }

private struct Blurred: View {
    let taps: Taps
    var body: some View {
        VStack {
            Button("Dentro") { taps.names.append("Dentro") }.blur(radius: 2)
            Button("Después") { taps.names.append("Después") }
        }
    }
}

@Suite(.serialized) @MainActor
 struct BlurInteractionTests {
    @MainActor
    @Test func clicksReachViewsInsideAndAfterABlur() throws {
        let taps = Taps()
        let screen = Screen(Blurred(taps: taps))
        try screen.click("Dentro")
        try screen.click("Después")
        #expect(taps.names == ["Dentro", "Después"])
    }

    @MainActor
    @Test func theHostingViewDrawsABlurredView() {
        let screen = Screen(Color.red.frame(width: 40, height: 40).blur(radius: 4))
        #expect(screen.hosting.presentedItems.contains { if case .beginBlur? = $0.content { true } else { false } })
        #expect(screen.hosting.renderingError == nil)
    }
}
#endif
