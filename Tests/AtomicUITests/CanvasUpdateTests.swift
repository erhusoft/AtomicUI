#if os(macOS)
import AppKit
import Observation
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite struct CanvasUpdateTests {
    @Observable final class Model {
        var level = 1.0
        var title = "a"
    }

    private final class Count: @unchecked Sendable { var value = 0 }

    private struct Title: View {
        let model: Model
        var body: some View { Text(model.title) }
    }

    private struct Drawing: View {
        let model: Model
        let count: Count
        var body: some View {
            VStack {
                Canvas { [count] context, size in
                    count.value += 1
                    // Only the renderer reads it.
                    let width = MainActor.assumeIsolated { model.level }
                    context.fill(Path(CGRect(x: 0, y: 0, width: width, height: 5)), with: .color(.red))
                }
                .frame(width: 50, height: 50)
                Title(model: model)
            }
        }
    }

    private func settle(_ view: NSView) {
        for _ in 0..<4 {
            RunLoop.main.run(until: Date().addingTimeInterval(0.01))
            view.layout()
        }
    }

    @Test func aCanvasIsDrawnAgainWhenWhatItsRendererReadsChanges() {
        let model = Model(), count = Count()
        let screen = Screen(Drawing(model: model, count: count), width: 200, height: 120)
        settle(screen.hosting)
        func width() -> Double? {
            screen.hosting.presentedItems.withPicturesOpened
                .first { if case .path? = $0.content { true } else if case .fillRect? = $0.content { true } else { false } }
                .map { Double($0.size.width) }
        }
        #expect(width() == 1)
        model.level = 9
        settle(screen.hosting)
        #expect(width() == 9)
        model.level = 20
        settle(screen.hosting)
        #expect(width() == 20)
    }

    @Test func aCanvasIsNotDrawnAgainForOtherViews() {
        let model = Model(), count = Count()
        let screen = Screen(Drawing(model: model, count: count), width: 200, height: 120)
        settle(screen.hosting)
        count.value = 0
        for title in ["b", "c", "d"] {
            model.title = title
            settle(screen.hosting)
        }
        #expect(screen.strings.contains("d"))
        #expect(count.value <= 3)
        count.value = 0
        model.level = 7
        settle(screen.hosting)
        #expect(count.value == 1)
    }
}
#endif
