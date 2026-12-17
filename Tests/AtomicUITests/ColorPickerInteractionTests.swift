#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Box: @unchecked Sendable {
    var color: Color
    init(_ color: Color) { self.color = color }
}

private struct Picker: View {
    let box: Box
    var opacity = true
    @State private var color: Color

    init(box: Box, opacity: Bool = true) {
        self.box = box
        self.opacity = opacity
        _color = State(initialValue: box.color)
    }

    var body: some View {
        ColorPicker("Tint", selection: Binding(get: { color }, set: { color = $0; box.color = $0 }),
                    supportsOpacity: opacity)
    }
}

@MainActor @Suite(.serialized) struct ColorPickerInteractionTests {
    /// The centre of the last drawn shape of `color`.
    private func centre<V: View>(of color: Color, in screen: Screen<V>) -> CGPoint? {
        func same(_ r: Double, _ g: Double, _ b: Double, _ a: Double) -> Bool {
            abs(r - color.red) < 0.01 && abs(g - color.green) < 0.01 && abs(b - color.blue) < 0.01
                && abs(a - color.opacity) < 0.01
        }
        var found: CGPoint?
        for item in screen.hosting.presentedItems {
            let point = CGPoint(x: item.frame.x + item.size.width / 2, y: item.frame.y + item.size.height / 2)
            switch item.content {
            case .roundedRect(_, let r, let g, let b, let a)?, .ellipse(let r, let g, let b, let a)?,
                 .fillRect(let r, let g, let b, let a)?:
                if same(r, g, b, a) { found = point }
            default: break
            }
        }
        return found
    }

    @Test func itShowsTheChosenColorNextToItsLabel() throws {
        let box = Box(Color(red: 0.2, green: 0.6, blue: 0.4))
        let screen = Screen(Picker(box: box), width: 300, height: 360)
        #expect(screen.strings.contains("Tint"))
        #expect(centre(of: box.color, in: screen) != nil)
    }

    @Test func aColorOfThePaletteIsChosen() throws {
        let box = Box(Color(red: 0.2, green: 0.6, blue: 0.4))
        let screen = Screen(Picker(box: box), width: 300, height: 360)
        let swatch = try #require(centre(of: box.color, in: screen))
        screen.click(x: swatch.x, y: swatch.y)
        #expect(screen.strings.contains("Red") && screen.strings.contains("Opacity"))
        let red = Color(red: 1, green: 0.23, blue: 0.19)
        let preset = try #require(centre(of: red, in: screen))
        screen.click(x: preset.x, y: preset.y)
        #expect(abs(box.color.red - 1) < 0.01 && abs(box.color.green - 0.23) < 0.01)
    }

    @Test func eachSliderSetsItsComponent() throws {
        let box = Box(Color(red: 0.2, green: 0.6, blue: 0.4))
        let screen = Screen(Picker(box: box), width: 300, height: 360)
        let swatch = try #require(centre(of: box.color, in: screen))
        screen.click(x: swatch.x, y: swatch.y)
        let label = try #require(screen.texts.last { $0.string == "Blue" })
        // The far end of the slider beside the label.
        let track = try #require(screen.hosting.presentedItems.last { item in
            if case .capsule? = item.content { return abs(item.frame.y + 2 - (label.y + 8)) < 10 && item.frame.x > label.x }
            return false
        })
        _ = track
        let ends = screen.hosting.presentedItems.filter { item in
            if case .capsule? = item.content { return abs(item.frame.y - track.frame.y) < 1 }
            return false
        }
        let right = ends.map { $0.frame.x + $0.size.width }.max() ?? 0
        screen.click(x: right - 1, y: track.frame.y + 2)
        #expect(box.color.blue > 0.95)
        #expect(abs(box.color.red - 0.2) < 0.01 && abs(box.color.green - 0.6) < 0.01)
    }

    @Test func withoutOpacityThereIsNoOpacitySlider() throws {
        let box = Box(Color(red: 0.2, green: 0.6, blue: 0.4))
        let screen = Screen(Picker(box: box, opacity: false), width: 300, height: 360)
        let swatch = try #require(centre(of: box.color, in: screen))
        screen.click(x: swatch.x, y: swatch.y)
        #expect(screen.strings.contains("Red") && !screen.strings.contains("Opacity"))
    }
}
#endif
