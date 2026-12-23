#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Fields: View {
    @State var name = "hello world"
    @State var secret = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            TextField("Name", text: $name)
            SecureField("Pass", text: $secret)
            Text("name=\(name)")
            Text("secret=\(secret)")
            Spacer()
        }
    }
}

@MainActor @Suite(.serialized) struct TextFieldEditingTests {
    private let screen = Screen(Fields(), width: 320, height: 200)
    private let pasteboard = NSPasteboard(name: NSPasteboard.Name("AtomicUITests.\(UUID().uuidString)"))

    init() {
        screen.hosting.pasteboard = pasteboard
    }

    /// Focuses the field with a click right of its text, which leaves the cursor at the end.
    private func clickAfterTheText() throws {
        let text = try #require(screen.texts.last { $0.string == "hello world" })
        screen.click(x: text.x + width("hello world") + 6, y: text.y + 2)
    }

    private var value: String? {
        screen.strings.first { $0.hasPrefix("name=") }.map { String($0.dropFirst(5)) }
    }

    private func key(_ code: UInt16, _ characters: String, _ modifiers: NSEvent.ModifierFlags = []) {
        let event = NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0,
            context: nil, characters: characters, charactersIgnoringModifiers: characters, isARepeat: false,
            keyCode: code)!
        if modifiers.contains(.command) {
            _ = screen.hosting.performKeyEquivalent(with: event)
        } else {
            screen.hosting.keyDown(with: event)
        }
        screen.settle()
    }

    private func left(_ modifiers: NSEvent.ModifierFlags = []) {
        key(123, "\u{F702}", modifiers.union([.numericPad, .function]))
    }

    private func type(_ string: String) {
        screen.hosting.insertText(string, replacementRange: NSRange(location: NSNotFound, length: 0))
        screen.settle()
    }

    /// The text drawn in the first field, whose left edge is where its characters are counted from.
    private func line() throws -> (string: String, x: Double, y: Double) {
        try #require(screen.texts.first { $0.string == value })
    }

    private func width(_ string: String) -> Double {
        AppKitTextMeasurer().size(of: Text(string), proposal: .unspecified).width
    }

    private var highlights: Int {
        screen.hosting.presentedItems.filter {
            guard case .fillRect(let red, _, let blue, _)? = $0.content else { return false }
            return blue == 1 && red > 0.5 && red < 1
        }.count
    }

    private func press(_ x: Double, _ y: Double, at time: Double = 0) {
        _ = screen.hosting.graphHost?.send(.down(LayoutPoint(x: x, y: y), time: time))
        _ = screen.hosting.graphHost?.send(.up(LayoutPoint(x: x, y: y), time: time + 0.05))
        screen.settle()
    }

    @Test func aClickPutsTheCursorThere() throws {
        let text = try line()
        press(text.x + width("hello"), text.y + 8)
        type(",")
        #expect(value == "hello, world")
    }

    @Test func theArrowsMoveAndSelect() throws {
        try clickAfterTheText()
        left()
        left()
        type("-")
        #expect(value == "hello wor-ld")
        left(.shift)
        left(.shift)
        #expect(highlights == 1)
        type("!")
        #expect(value == "hello wo!ld" && highlights == 0)
        left(.option)
        type(">")
        #expect(value == "hello >wo!ld")
    }

    @Test func draggingSelectsAndTheClipboardWorks() throws {
        let text = try line()
        let host = screen.hosting.graphHost
        _ = host?.send(.down(LayoutPoint(x: text.x, y: text.y + 8), time: 0))
        _ = host?.send(.move(LayoutPoint(x: text.x + width("hello "), y: text.y + 8), time: 0.1))
        _ = host?.send(.up(LayoutPoint(x: text.x + width("hello "), y: text.y + 8), time: 0.2))
        screen.settle()
        #expect(highlights == 1)
        key(7, "x", .command)
        #expect(value == "world" && pasteboard.string(forType: .string) == "hello ")
        key(0, "a", .command)
        key(8, "c", .command)
        #expect(pasteboard.string(forType: .string) == "world")
        key(124, "\u{F703}", [.numericPad, .function])
        key(9, "v", .command)
        #expect(value == "worldworld")
    }

    @Test func aDoubleClickSelectsTheWord() throws {
        let text = try line()
        let x = text.x + width("hello wo")
        press(x, text.y + 8, at: 0)
        press(x, text.y + 8, at: 0.2)
        type("there")
        #expect(value == "hello there")
    }

    @Test func aSecureFieldHidesWhatIsTypedAndDoesNotCopyIt() throws {
        try screen.click("Pass")
        type("abc")
        #expect(screen.strings.contains("\u{F79A}\u{F79A}\u{F79A}") && screen.strings.contains("secret=abc"))
        #expect(!screen.strings.contains("abc"))
        pasteboard.clearContents()
        key(0, "a", .command)
        key(8, "c", .command)
        key(7, "x", .command)
        #expect(pasteboard.string(forType: .string) == nil && screen.strings.contains("secret=abc"))
    }

    @Test func aLongTextKeepsTheCursorInSight() throws {
        try clickAfterTheText()
        type(String(repeating: " and more", count: 8))
        let text = try line()
        // It starts left of the field, and what is outside is clipped.
        #expect(text.x < 0 && screen.hosting.renderingError == nil)
        key(123, "\u{F702}", [.command, .numericPad, .function])
        screen.hosting.doCommand(by: #selector(NSResponder.moveToBeginningOfLine(_:)))
        screen.settle()
        #expect(try line().x > 0)
    }
}
#endif
