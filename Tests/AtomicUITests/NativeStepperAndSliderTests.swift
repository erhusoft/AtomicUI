#if os(macOS)
import Testing
import AppKit
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct Counter: View {
    @State var count = 5

    var body: some View {
        VStack(alignment: .leading) {
            Stepper("Cantidad", value: $count, in: 0...6)
            Text("count \(count)")
        }
    }
}

@MainActor @Suite(.serialized) struct NativeStepperAndSliderTests {
    private func control<V: View>(_ kind: RenderControl.Kind, in screen: Screen<V>) throws -> (RenderControl, NSRect) {
        let item = try #require(screen.hosting.presentedItems.first { item in
            if case let .control(control)? = item.content { return control.kind == kind }
            return false
        })
        guard case let .control(control)? = item.content else { throw CancellationError() }
        return (control, NSRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height))
    }

    @Test func theUpperArrowGoesUpAndTheLowerDownWithinTheBounds() throws {
        let screen = Screen(Counter())
        let (_, arrows) = try control(.stepper, in: screen)
        #expect(arrows.size == NSSize(width: 13, height: 20))
        screen.click(x: arrows.midX, y: arrows.minY + 4)
        #expect(screen.strings.contains("count 6"))
        screen.click(x: arrows.midX, y: arrows.minY + 4)
        #expect(screen.strings.contains("count 6"))
        screen.click(x: arrows.midX, y: arrows.maxY - 4)
        #expect(screen.strings.contains("count 5"))
        // The stepper is no wider than its label and arrows.
        let label = try #require(screen.hosting.presentedItems.first { item in
            if case .text("Cantidad", _, _, _, _, _, _, _, _)? = item.content { return true }
            return false
        })
        #expect(arrows.minX - (label.frame.x + label.size.width) == 8)
    }

    @Test func aSliderWithAStepHasATickMarkForEachValue() throws {
        let screen = Screen(Slider(value: .constant(4), in: 0...10, step: 2).controlSize(.small))
        let (slider, frame) = try control(.slider, in: screen)
        #expect(slider.tickMarks == 6 && slider.value == 0.4 && slider.size == .small)
        #expect(frame.height == 16)
    }
}
#endif
