#if canImport(AppKit)
import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class Probe {
    var move: (() -> Void)?
}

private struct Sliding: View {
    @State var moved = false
    let probe: Probe

    var body: some View {
        probe.move = { withAnimation(.linear(duration: 1)) { moved.toggle() } }
        return VStack(alignment: .leading) {
            Color(red: 1, green: 0, blue: 0).frame(width: 10, height: 10)
                .offset(x: moved ? 60 : 0)
        }
    }
}

private struct Vanishing: View {
    @State var gone = false
    let probe: Probe
    let symbol: Bool

    var body: some View {
        probe.move = { withAnimation(.linear(duration: 1)) { gone = true } }
        return VStack {
            if !gone {
                if symbol {
                    Image(systemName: "square.fill").font(.system(size: 40))
                        .foregroundColor(Color(red: 1, green: 0, blue: 0))
                } else {
                    Image("atomic-test-fading")
                }
            }
        }
    }
}

@Suite(.serialized) @MainActor
 struct AnimationHostingTests {
    @MainActor
    @Test func theWindowDrawsTheStepsInBetween() {
        let probe = Probe()
        let hosting = NSHostingView(rootView: Sliding(probe: probe))
        hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        var now = 10.0
        hosting.animationClock = { now }
        hosting.layout()
        func x() -> CGFloat? {
            hosting.layout()
            return hosting.presentedItems.first { if case .fillRect? = $0.content { true } else { false } }?.frame.x
        }
        let start = x()!
        #expect(!hosting.isAnimationRunning)
        probe.move?()
        #expect(x() == start)
        #expect(hosting.isAnimationRunning)
        now = 10.5
        #expect(x() == start + 30)
        now = 11.5
        #expect(x() == start + 60)
        #expect(!hosting.isAnimationRunning)
    }

    /// Images and symbols have to take part in fades as everything else does.
    @MainActor
    @Test func anImageFadesOut() throws {
        let image = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
            NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1).setFill()
            rect.fill()
            return true
        }
        #expect(image.setName("atomic-test-fading"))
        defer { image.setName(nil) }
        for symbol in [false, true] {
            let probe = Probe()
            let hosting = NSHostingView(rootView: Vanishing(probe: probe, symbol: symbol))
            hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
            var now = 10.0
            hosting.animationClock = { now }
            hosting.layout()
            /// The strongest alpha among the red pixels of the view.
            func strongest() throws -> Double {
                let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
                hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
                return (0..<bitmap.pixelsWide).flatMap { x in
                    (0..<bitmap.pixelsHigh).compactMap { y in bitmap.colorAt(x: x, y: y) }
                }.filter { $0.redComponent > 0.7 && $0.greenComponent < 0.35 }.map { $0.alphaComponent }.max() ?? 0
            }
            #expect(try strongest() > 0.9)
            probe.move?()
            hosting.layout()
            now = 10.75
            let fading = try strongest()
            #expect(fading > 0.1 && fading < 0.4)
        }
    }

    /// The clock of the window runs by itself and stops when there is nothing left to move.
    @MainActor
    @Test(.timeLimit(.minutes(1))) func theTimerRunsOnlyWhileSomethingMoves() async throws {
        let probe = Probe()
        let hosting = NSHostingView(rootView: Sliding(probe: probe))
        hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        hosting.layout()
        probe.move?()
        hosting.layout()
        #expect(hosting.isAnimationRunning)
        while hosting.isAnimationRunning {
            try await Task.sleep(for: .milliseconds(50))
        }
    }
}
#endif
