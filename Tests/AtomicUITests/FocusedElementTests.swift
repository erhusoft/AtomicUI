#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor private final class Typed {
    var amount = 0.0, submits = 0
    var ask: (Int?) -> Void = { _ in }
    var state: () -> Int? = { nil }
}

private struct Fields: View {
    let typed: Typed
    @FocusState private var focus: Int?
    @State private var first = "uno"
    @State private var second = "dos\ntres"
    @State private var amount = 0.0

    var body: some View {
        let focus = $focus
        typed.ask = { focus.wrappedValue = $0 }
        typed.state = { focus.wrappedValue }
        return VStack {
            TextField("A", text: $first).focused($focus, equals: 0)
            TextEditor(text: $second).frame(height: 60).focused($focus, equals: 1)
            TextField("C", value: $amount, format: .number).focused($focus, equals: 2).onSubmit { typed.submits += 1 }
                .onChange(of: amount) { typed.amount = $1 }
        }.frame(width: 260, height: 200)
    }
}

@MainActor private final class FieldsScreen {
    let typed = Typed()
    let window: NSWindow
    let hosting: NSHostingView<Fields>

    init() {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 260, height: 200), styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        hosting = NSHostingView(rootView: Fields(typed: typed))
        window.contentView = hosting
        window.makeFirstResponder(hosting)
        settle()
    }

    func settle() { for _ in 0..<4 { hosting.layout() } }

    func focus(_ field: Int?) {
        typed.ask(field)
        settle()
    }

    var focused: NSAccessibilityElement? { hosting.accessibilityFocusedUIElement as? NSAccessibilityElement }

    deinit { MainActor.assumeIsolated { window.close() } }
}

@MainActor @Suite struct FocusedElementTests {
    @Test func theFieldWithTheKeyboardIsTheFocusedElement() throws {
        let screen = FieldsScreen()
        screen.focus(0)
        #expect(screen.focused?.accessibilityRole() == .textField)
        #expect(screen.focused?.accessibilityValue() as? String == "uno")
        screen.focus(1)
        #expect(screen.focused?.accessibilityRole() == .textArea)
        screen.focus(nil)
        #expect(screen.focused == nil)
    }

    @Test func itsTextIsReadAndTypedByPlaces() throws {
        let screen = FieldsScreen()
        screen.focus(0)
        let field = try #require(screen.focused)
        #expect(field.accessibilitySelectedText() == "uno")
        #expect(field.accessibilityNumberOfCharacters() == 3)
        field.setAccessibilitySelectedTextRange(NSRange(location: 1, length: 1))
        #expect(field.accessibilitySelectedText() == "n")
        field.setAccessibilitySelectedText("\u{1F600}Y")
        screen.settle()
        #expect(screen.focused?.accessibilityValue() as? String == "u\u{1F600}Yo")
        // Places are counted in UTF-16 units.
        #expect(screen.focused?.accessibilitySelectedTextRange() == NSRange(location: 4, length: 0))
        #expect(field.accessibilityString(for: NSRange(location: 90, length: 1)) == nil)
    }

    @Test func aTextEditorTellsItsLines() throws {
        let screen = FieldsScreen()
        screen.focus(1)
        let editor = try #require(screen.focused)
        #expect(editor.accessibilityLine(for: 5) == 1)
        #expect(editor.accessibilityRange(forLine: 0) == NSRange(location: 0, length: 4))
        #expect(editor.accessibilityRange(forLine: 1) == NSRange(location: 4, length: 4))
        #expect(editor.accessibilityRange(forLine: 2).location == NSNotFound)
        #expect(!editor.isAccessibilitySelectorAllowed(#selector(NSAccessibilityElement.accessibilityPerformConfirm)))
    }

    @Test func aFormatReadsWhatIsPutInItsField() throws {
        let screen = FieldsScreen()
        screen.focus(2)
        let field = try #require(screen.focused)
        field.setAccessibilityValue("25")
        screen.settle()
        #expect(screen.typed.amount == 25)
        #expect(field.accessibilityPerformConfirm())
        screen.settle()
        #expect(screen.typed.submits == 1)
    }

    @Test func aStateWithNoFieldForItsValueGoesBackToTheFocusedOne() {
        let screen = FieldsScreen()
        screen.focus(0)
        screen.focus(99)
        #expect(screen.typed.state() == 0)
        #expect(screen.focused?.accessibilityValue() as? String == "uno")
        screen.focus(2)
        #expect(screen.typed.state() == 2)
        screen.focus(nil)
        screen.focus(99)
        #expect(screen.typed.state() == nil)
        #expect(screen.focused == nil)
    }
}
#endif
