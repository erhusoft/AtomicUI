#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Controls: View {
    @Environment(\.colorScheme) private var scheme
    @State private var name = "field text"
    @State private var notes = "editor text"
    @State private var on = true
    @State private var choice = 1

    var body: some View {
        VStack(spacing: 8) {
            Text(scheme == .dark ? "is dark" : "is light")
            Button("button text") {}
            TextField("", text: $name)
            TextEditor(text: $notes).frame(height: 40)
            Toggle("toggle text", isOn: $on).toggleStyle(ButtonToggleStyle())
            Menu("menu text") { Button("item") {} }
            Picker("", selection: $choice) { Text("first segment").tag(1); Text("other segment").tag(2) }
                .pickerStyle(SegmentedPickerStyle())
            Picker("", selection: $choice) { Text("popup text").tag(1) }
            TabView {
                Text("page").tabItem { Text("tab text") }
                Text("page two").tabItem { Text("second tab") }
            }
        }
    }
}

@MainActor @Suite(.serialized) struct DarkModeTests {
    private static let labels = [
        "button text", "field text", "editor text", "menu text", "first segment", "other segment", "popup text",
        "tab text", "second tab",
    ]

    private func screen(_ name: NSAppearance.Name) -> Screen<Controls> {
        let screen = Screen(Controls(), width: 320, height: 420)
        screen.hosting.appearance = NSAppearance(named: name)
        screen.hosting.viewDidChangeEffectiveAppearance()
        screen.settle()
        return screen
    }

    /// The brightness of what is behind a text, and the brightness furthest from it, which is that of its letters, as
    /// they show on the window's background: the native bezels of the dark appearance let it show through.
    private func contrast(of string: String, in screen: Screen<Controls>) throws -> (behind: Double, letters: Double) {
        let text = try #require(screen.texts.first { $0.string == string })
        let bitmap = try #require(screen.hosting.bitmapImageRepForCachingDisplay(in: screen.hosting.bounds))
        screen.hosting.cacheDisplay(in: screen.hosting.bounds, to: bitmap)
        let scale = Double(bitmap.pixelsWide) / screen.hosting.bounds.width
        var background = 0.0
        screen.hosting.effectiveAppearance.performAsCurrentDrawingAppearance {
            let color = NSColor.windowBackgroundColor.usingColorSpace(.sRGB) ?? .gray
            background = (color.redComponent + color.greenComponent + color.blueComponent) / 3
        }
        var values: [Double] = []
        for y in Int((text.y + 2) * scale)..<Int((text.y + 13) * scale) {
            for x in Int((text.x - 3) * scale)..<Int((text.x + 36) * scale) {
                guard let color = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB),
                      color.alphaComponent > 0.05 else { continue }
                // What the color lets through comes from the background.
                let own = (color.redComponent + color.greenComponent + color.blueComponent) / 3
                values.append(own * color.alphaComponent + (1 - color.alphaComponent) * background)
            }
        }
        values.sort()
        let behind = try #require(values.isEmpty ? nil : values[values.count / 2])
        let letters = behind - values.first! > values.last! - behind ? values.first! : values.last!
        return (behind, letters)
    }

    @Test func controlsCanBeReadInDarkMode() throws {
        let screen = screen(.darkAqua)
        #expect(screen.strings.contains("is dark"))
        for label in Self.labels {
            let seen = try contrast(of: label, in: screen)
            #expect(seen.behind < 0.5 && seen.letters - seen.behind > 0.3, "\(label): \(seen)")
        }
    }

    @Test func controlsCanBeReadInLightMode() throws {
        let screen = screen(.aqua)
        #expect(screen.strings.contains("is light"))
        for label in Self.labels {
            let seen = try contrast(of: label, in: screen)
            #expect(seen.behind > 0.7 && seen.behind - seen.letters > 0.3, "\(label): \(seen)")
        }
    }

    @Test func changingTheSystemAppearanceRedraws() throws {
        let screen = screen(.aqua)
        screen.hosting.appearance = NSAppearance(named: .darkAqua)
        screen.hosting.viewDidChangeEffectiveAppearance()
        screen.settle()
        #expect(try contrast(of: "button text", in: screen).behind < 0.5)
    }
}
#endif
