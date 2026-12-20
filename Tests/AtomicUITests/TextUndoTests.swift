#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Fields: View {
    @State var name = ""
    @State var notes = ""

    var body: some View {
        VStack(spacing: 4) {
            Text("name=\(name);notes=\(notes)")
            TextField("Name", text: $name)
            TextEditor(text: $notes)
        }
    }
}

@MainActor @Suite(.serialized) struct TextUndoTests {
    private func type(_ string: String, in screen: Screen<Fields>) {
        for character in string {
            screen.hosting.insertText(String(character), replacementRange: NSRange(location: NSNotFound, length: 0))
        }
        screen.settle()
    }

    private func shortcut(_ characters: String, shift: Bool = false, in screen: Screen<Fields>) throws {
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: shift ? [.command, .shift] : .command,
            timestamp: 0, windowNumber: 0, context: nil, characters: characters,
            charactersIgnoringModifiers: characters, isARepeat: false, keyCode: 6))
        #expect(screen.hosting.performKeyEquivalent(with: event))
        screen.settle()
    }

    private func result(_ screen: Screen<Fields>) -> String? {
        screen.strings.first { $0.hasPrefix("name=") }
    }

    @Test func commandZUndoesAndShiftRedoes() throws {
        let screen = Screen(Fields(), width: 280, height: 240)
        try screen.click("Name")
        type("ab cd", in: screen)
        try shortcut("z", in: screen)
        #expect(result(screen) == "name=ab ;notes=")
        try shortcut("Z", shift: true, in: screen)
        #expect(result(screen) == "name=ab cd;notes=")
    }

    @Test func eachInputKeepsItsOwnHistory() throws {
        let screen = Screen(Fields(), width: 280, height: 240)
        try screen.click("Name")
        type("ab", in: screen)
        screen.hosting.doCommand(by: #selector(NSResponder.insertTab(_:)))
        screen.settle()
        type("cd", in: screen)
        try shortcut("z", in: screen)
        #expect(result(screen) == "name=ab;notes=")
    }

    @Test func editorUndoRestoresTheSelectionAndRedoReplacesIt() throws {
        let screen = Screen(Fields(), width: 280, height: 240)
        try screen.click("Name")
        screen.hosting.doCommand(by: #selector(NSResponder.insertTab(_:)))
        screen.settle()
        type("first", in: screen)
        screen.hosting.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        type("second", in: screen)
        screen.hosting.selectAll(nil)
        type("x", in: screen)
        #expect(result(screen) == "name=;notes=x")
        try shortcut("z", in: screen)
        #expect(result(screen) == "name=;notes=first\nsecond")
        #expect(screen.hosting.graphHost?.selectedText() == "first\nsecond")
        try shortcut("Z", shift: true, in: screen)
        #expect(result(screen) == "name=;notes=x")
        #expect(screen.hosting.graphHost?.selectedText() == nil)
    }

    @Test func aOneCharacterPasteIsItsOwnUndoStep() throws {
        let screen = Screen(Fields(), width: 280, height: 240)
        let pasteboard = NSPasteboard.withUniqueName()
        defer { pasteboard.releaseGlobally() }
        screen.hosting.pasteboard = pasteboard
        pasteboard.setString("x", forType: .string)
        try screen.click("Name")
        type("ab", in: screen)
        screen.hosting.paste(nil)
        screen.settle()
        #expect(result(screen) == "name=abx;notes=")
        try shortcut("z", in: screen)
        #expect(result(screen) == "name=ab;notes=")
        try shortcut("Z", shift: true, in: screen)
        #expect(result(screen) == "name=abx;notes=")
    }

    @Test func theEditMenuActionsWork() throws {
        let screen = Screen(Fields(), width: 280, height: 240)
        try screen.click("Name")
        type("ab", in: screen)
        screen.hosting.undo(nil)
        screen.settle()
        #expect(result(screen) == "name=;notes=")
        screen.hosting.redo(nil)
        screen.settle()
        #expect(result(screen) == "name=ab;notes=")
    }
}
#endif
