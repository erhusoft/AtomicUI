#if canImport(AppKit)
import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private let red = Color(red: 1, green: 0, blue: 0)
private let blue = Color(red: 0, green: 0, blue: 1)

@MainActor
private struct Mounted<V: View> {
    let window: NSWindow
    let hosting: NSHostingView<V>

    init(_ view: V, width: Double = 300, height: Double = 200) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                          styleMask: [.titled], backing: .buffered, defer: true)
        hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        hosting.layout()
    }

    var items: [DisplayListItem] {
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items
    }

    /// The text that starts with `prefix`.
    func text(_ prefix: String) -> String? {
        for item in items {
            if case let .text(string, _, _, _, _, _, _, _, _)? = item.content, string.hasPrefix(prefix) { return string }
        }
        return nil
    }

    /// The frames of the rectangles filled with `color`.
    func fills(red r: Double, blue b: Double) -> [NSRect] {
        items.compactMap { item in
            guard case let .fillRect(red, _, blue, _)? = item.content, red == r, blue == b else { return nil }
            return NSRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
        }
    }

    var hasFocusRing: Bool {
        items.contains { if case .strokeRoundedRect? = $0.content { true } else { false } }
    }

    func click(_ x: Double, _ y: Double) {
        let location = hosting.convert(NSPoint(x: x, y: y), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = NSEvent.mouseEvent(
                with: type, location: location, modifierFlags: [], timestamp: 0,
                windowNumber: window.windowNumber, context: nil, eventNumber: 0, clickCount: 1, pressure: 1)!
            if type == .leftMouseDown { hosting.mouseDown(with: event) } else { hosting.mouseUp(with: event) }
        }
        hosting.layout()
    }

    func key(_ characters: String, code: UInt16, up: Bool = false, repeating: Bool = false) {
        let event = NSEvent.keyEvent(
            with: up ? .keyUp : .keyDown, location: .zero, modifierFlags: [], timestamp: 0,
            windowNumber: window.windowNumber, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: repeating, keyCode: code)!
        if up { hosting.keyUp(with: event) } else { hosting.keyDown(with: event) }
        hosting.layout()
    }
}

private let upArrow = "\u{f700}"

private struct FocusedLater: View {
    let atOnce: Bool
    @State var count = 0
    @FocusState var focused: Bool

    var body: some View {
        VStack(spacing: 0) {
            red.frame(width: 100, height: 30)
                .focusable()
                .focused($focused)
                .onKeyPress(.upArrow) {
                    count += 1
                    return .handled
                }
            Button("focus") { focused = true }
            Text("count \(count)")
        }
        .onAppear { if atOnce { focused = true } }
    }
}

private struct Arrows: View {
    @State var count = 0
    @State var released = "none"
    @State var text = ""

    var body: some View {
        VStack(spacing: 0) {
            red.frame(width: 100, height: 30)
                .focusable()
                .onKeyPress(.upArrow) {
                    count += 1
                    return .handled
                }
                .onKeyPress(phases: .up) { press in
                    released = press.key == .upArrow ? "arrow" : "other"
                    return .ignored
                }
            TextField("Field", text: $text)
                .frame(width: 100)
                .onKeyPress(characters: .decimalDigits) { _ in .handled }
            Text("n \(count) \(released) [\(text)]")
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

@MainActor @Suite(.serialized) struct OnKeyPressTests {
    /// A view that gets the focus from its state hears the keys of the window without having been clicked.
    @Test func theFocusBringsTheKeysOfTheWindow() throws {
        let screen = Mounted(FocusedLater(atOnce: true))
        #expect(screen.window.firstResponder === screen.hosting)
        screen.window.sendEvent(try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: [], timestamp: 0, windowNumber: screen.window.windowNumber,
            context: nil, characters: upArrow, charactersIgnoringModifiers: upArrow, isARepeat: false, keyCode: 126)))
        screen.hosting.layout()
        #expect(screen.text("count") == "count 1")

        // Nothing asked for the focus: the keyboard stays where it was.
        let idle = Mounted(FocusedLater(atOnce: false))
        #expect(idle.window.firstResponder !== idle.hosting)
    }

    @Test func aFocusedViewHearsTheKeysItAsksFor() {
        let view = Mounted(Arrows())
        view.key(upArrow, code: 126)
        #expect(view.text("n ") == "n 0 none []", "nothing has the keyboard yet")
        view.click(50, 15)
        view.key(upArrow, code: 126)
        view.key(upArrow, code: 126, repeating: true)
        #expect(view.text("n ") == "n 2 none []")
        view.key(upArrow, code: 126, up: true)
        #expect(view.text("n ") == "n 2 arrow []")
    }

    @Test func aKeyTakenAroundATextFieldIsNotTyped() {
        let view = Mounted(Arrows())
        view.click(50, 40)
        view.key("a", code: 0)
        view.key("1", code: 18)
        view.key("b", code: 11)
        #expect(view.text("n ") == "n 0 none [ab]")
    }

    @Test func keyPressesHaveTheirKeyCharactersAndPhase() {
        let press = KeyPress(phase: .down, key: "a", characters: "A", modifiers: .shift)
        #expect(press.key == KeyEquivalent("a"))
        #expect(press.characters == "A")
        #expect(KeyPress.Phases.all == [.down, .repeat, .up])
        #expect(KeyEquivalent.pageDown.character == "\u{f72d}")
    }
}

private struct FocusLabel: View {
    @Environment(\.isFocused) private var isFocused

    var body: some View {
        Text(isFocused ? "focused yes" : "focused no").frame(width: 100, height: 30)
    }
}

private struct Rings: View {
    let ringless: Bool

    var body: some View {
        VStack(spacing: 0) {
            if ringless {
                FocusLabel().focusable().focusEffectDisabled()
            } else {
                FocusLabel().focusable()
            }
            Color(red: 0, green: 1, blue: 0).frame(width: 100, height: 30)
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

private struct Requested: View {
    @FocusState var on: Bool

    var body: some View {
        VStack(spacing: 0) {
            FocusLabel().focusable().focused($on)
            Button("Focus") { on = true }
            Text(on ? "state on" : "state off")
        }
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

private struct Defaulted: View {
    enum Field: Hashable { case first, second }

    @FocusState var field: Field?
    @State var first = ""
    @State var second = ""

    var body: some View {
        VStack(spacing: 0) {
            TextField("First", text: $first).focused($field, equals: .first)
            TextField("Second", text: $second).focused($field, equals: .second)
            Text("fields \(first)/\(second)")
        }
        .defaultFocus($field, .second)
        .frame(width: 300, height: 200, alignment: .topLeading)
    }
}

@MainActor @Suite(.serialized) struct FocusableTests {
    @Test func aFocusableViewKnowsItHasTheKeyboardAndShowsARing() {
        let view = Mounted(Rings(ringless: false))
        #expect(view.text("focused") == "focused no")
        #expect(!view.hasFocusRing)
        view.click(50, 15)
        #expect(view.text("focused") == "focused yes")
        #expect(view.hasFocusRing)
        view.click(50, 45)
        #expect(view.text("focused") == "focused no")
    }

    @Test func theRingCanBeTurnedOff() {
        let view = Mounted(Rings(ringless: true))
        view.click(50, 15)
        #expect(view.text("focused") == "focused yes")
        #expect(!view.hasFocusRing)
    }

    @Test func focusStateMovesTheKeyboardToAFocusableView() {
        let view = Mounted(Requested())
        #expect(view.text("state") == "state off")
        // The button is under the label.
        view.click(50, 40)
        #expect(view.text("state") == "state on")
        #expect(view.text("focused") == "focused yes")
    }

    @Test func defaultFocusPicksTheFieldThatStartsWithTheKeyboard() {
        let view = Mounted(Defaulted())
        view.key("z", code: 6)
        #expect(view.text("fields") == "fields /z")
    }
}

@MainActor @Suite(.serialized) struct HelpTests {
    @Test func helpBecomesATooltipOverItsView() {
        let view = Mounted(VStack(spacing: 0) {
            Text("a").frame(width: 100, height: 30).help("Explains a")
            Text("b").frame(width: 100, height: 30).help(Text("Explains ") + Text("b"))
            Text("c").frame(width: 100, height: 30).help(LocalizedStringKey("Explains c"))
        }.frame(width: 300, height: 200, alignment: .topLeading))
        #expect(view.hosting.helpTags.map(\.text) == ["Explains a", "Explains b", "Explains c"])
        #expect(view.hosting.helpTags.first?.rect == NSRect(x: 0, y: 0, width: 100, height: 30))
    }
}

private struct Inspected: View {
    @State var shown: Bool
    let width: Double?

    var body: some View {
        red.inspector(isPresented: $shown) {
            if let width {
                blue.inspectorColumnWidth(width)
            } else {
                blue
            }
        }
    }
}

@MainActor @Suite(.serialized) struct InspectorTests {
    @Test func aHiddenInspectorLeavesTheWholeWidth() {
        let view = Mounted(Inspected(shown: false, width: 120))
        #expect(view.fills(red: 1, blue: 0) == [NSRect(x: 0, y: 0, width: 300, height: 200)])
        #expect(view.fills(red: 0, blue: 1).isEmpty)
    }

    @Test func aShownInspectorTakesItsWidthAtTheTrailingEdge() {
        let view = Mounted(Inspected(shown: true, width: 120))
        let inspector = view.fills(red: 0, blue: 1)
        #expect(inspector == [NSRect(x: 180, y: 0, width: 120, height: 200)])
        let content = view.fills(red: 1, blue: 0)
        #expect(content.count == 1 && content[0].maxX <= 180 && content[0].width >= 170)
    }

    @Test func withoutAWidthTheInspectorTakesItsIdealOne() {
        let view = Mounted(Inspected(shown: true, width: nil), width: 800)
        #expect(view.fills(red: 0, blue: 1).first?.width == 270)
    }
}

@MainActor @Suite(.serialized) struct LabelStyleDrawingTests {
    @Test func labelStyleSelectsTheVisiblePartsOfEachLabel() {
        let view = Mounted(VStack {
            Label { Text("Title only") } icon: { Text("Hidden icon") }
                .labelStyle(.titleOnly)
            Label { Text("Hidden title") } icon: { Text("Icon only") }
            Label { Text("Restored title") } icon: { Text("Restored icon") }
                .labelStyle(.titleAndIcon)
        }.labelStyle(.iconOnly))
        #expect(view.text("Title only") == "Title only")
        #expect(view.text("Hidden icon") == nil)
        #expect(view.text("Hidden title") == nil)
        #expect(view.text("Icon only") == "Icon only")
        #expect(view.text("Restored title") == "Restored title")
        #expect(view.text("Restored icon") == "Restored icon")
    }
}
#endif
