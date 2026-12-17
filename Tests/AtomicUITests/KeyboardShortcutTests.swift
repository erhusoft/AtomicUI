#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private struct Commands: View {
    let log: Log
    @State var name = ""
    @State var notes = ""
    var isDisabled = false

    var body: some View {
        VStack(spacing: 4) {
            Text("name=\(name);notes=\(notes)")
            TextField("Name", text: $name)
            TextEditor(text: $notes)
            Button("save") { log.events.append("save") }
                .keyboardShortcut("s")
                .disabled(isDisabled)
            Button("go") { log.events.append("go") }
                .keyboardShortcut(.defaultAction)
            Button("plain") { log.events.append("plain") }
                .keyboardShortcut("p", modifiers: [])
            Button("shifted") { log.events.append("shifted") }
                .keyboardShortcut("s", modifiers: [.command, .shift])
        }
    }
}

private struct Submitting: View {
    let log: Log
    @State var name = ""

    var body: some View {
        VStack(spacing: 4) {
            TextField("Name", text: $name)
                .onSubmit { log.events.append("submit") }
            Button("go") { log.events.append("go") }
                .keyboardShortcut(.defaultAction)
        }
    }
}

private struct Presentations: View {
    let log: Log
    @State private var sheet = false
    @State private var nested = false
    @State private var question = false
    @State private var forced = false
    @State private var bare = false
    @State private var dialog = false
    @State private var legacy = false

    var body: some View {
        VStack(spacing: 4) {
            Button("sheet") { sheet = true }
                .keyboardShortcut("n")
                .sheet(isPresented: $sheet) {
                    Button("nested") { nested = true }
                        .sheet(isPresented: $nested) { Text("inner") }
                }
            Button("question") { question = true }
                .alert("Quit?", isPresented: $question) {
                    Button("Quit") { log.events.append("quit") }
                        .keyboardShortcut(.defaultAction)
                    Button("Stay", role: .cancel) { log.events.append("stay") }
                }
            Button("forced") { forced = true }
                .alert("Choose", isPresented: $forced) {
                    Button("Left") { log.events.append("left") }
                    Button("Right") { log.events.append("right") }
                }
            Button("bare") { bare = true }
                .alert("Done", isPresented: $bare) {}
            Button("dialog") { dialog = true }
                .confirmationDialog("Pick one", isPresented: $dialog) {
                    Button("This") { log.events.append("this") }
                }
            Button("legacy") { legacy = true }
                .alert(isPresented: $legacy) {
                    Alert(title: Text("Remove?"),
                          primaryButton: .destructive(Text("Remove")) { [log] in log.events.append("remove") },
                          secondaryButton: .cancel { [log] in log.events.append("keep") })
                }
        }
    }
}

@discardableResult
@MainActor private func press<V: View>(_ key: String, _ modifiers: NSEvent.ModifierFlags = [],
                                       in screen: Screen<V>) throws -> Bool {
    let event = try #require(NSEvent.keyEvent(
        with: .keyDown, location: .zero, modifierFlags: modifiers, timestamp: 0, windowNumber: 0, context: nil,
        characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 0))
    let taken = screen.hosting.performKeyEquivalent(with: event)
    screen.settle()
    return taken
}

private let escape = "\u{1b}"
private let enter = "\r"

@MainActor @Suite(.serialized) struct KeyboardShortcutTests {
    @Test func aShortcutPressesItsButton() throws {
        let log = Log()
        let screen = Screen(Commands(log: log), width: 260, height: 300)
        #expect(try press("s", .command, in: screen))
        #expect(try press("S", [.command, .shift], in: screen))
        #expect(try press("p", in: screen))
        #expect(try !press("q", .command, in: screen))
        #expect(try !press("s", .option, in: screen))
        #expect(log.events == ["save", "shifted", "plain"])
    }

    @Test func aDisabledButtonHasNoShortcut() throws {
        let log = Log()
        let screen = Screen(Commands(log: log, isDisabled: true), width: 260, height: 300)
        #expect(try !press("s", .command, in: screen))
        #expect(log.events.isEmpty)
    }

    @Test func typingComesBeforeShortcutsWithoutCommand() throws {
        let log = Log()
        let screen = Screen(Commands(log: log), width: 260, height: 300)
        try screen.click("Name")
        #expect(try !press("p", in: screen))
        #expect(try press("s", .command, in: screen))
        #expect(try press(enter, in: screen))
        #expect(log.events == ["save", "go"])
    }

    @Test func returnStaysInATextOfSeveralLines() throws {
        let log = Log()
        let screen = Screen(Commands(log: log, notes: "note"), width: 260, height: 300)
        try screen.click("note")
        #expect(try !press(enter, in: screen))
        screen.hosting.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        screen.settle()
        #expect(log.events.isEmpty)
    }

    @Test func returnSubmitsAFieldThatListens() throws {
        let log = Log()
        let screen = Screen(Submitting(log: log))
        try screen.click("Name")
        #expect(try !press(enter, in: screen))
        screen.hosting.doCommand(by: #selector(NSResponder.insertNewline(_:)))
        screen.settle()
        #expect(log.events == ["submit"])
    }

    @Test func escapeClosesTheSheetInFront() throws {
        let screen = Screen(Presentations(log: Log()), width: 300, height: 300)
        try screen.click("sheet")
        try screen.click("nested")
        // What is behind a sheet is out of reach.
        #expect(try !press("n", .command, in: screen))
        #expect(try press(escape, in: screen))
        #expect(!screen.strings.contains("inner") && screen.strings.contains("nested"))
        screen.hosting.doCommand(by: #selector(NSResponder.cancelOperation(_:)))
        screen.settle()
        #expect(!screen.strings.contains("nested"))
    }

    @Test func alertsTakeReturnAndEscape() throws {
        let log = Log()
        let screen = Screen(Presentations(log: log), width: 300, height: 300)
        try screen.click("question")
        try press(enter, in: screen)
        try screen.click("question")
        try press(escape, in: screen)
        #expect(log.events == ["quit", "stay"])
        #expect(!screen.strings.contains("Quit?"))
    }

    @Test func anAlertWithoutCancelIgnoresEscape() throws {
        let log = Log()
        let screen = Screen(Presentations(log: log), width: 300, height: 300)
        try screen.click("forced")
        #expect(try !press(escape, in: screen))
        #expect(screen.strings.contains("Choose") && log.events.isEmpty)
    }

    @Test func theOnlyButtonOfAnAlertTakesBothKeys() throws {
        let screen = Screen(Presentations(log: Log()), width: 300, height: 300)
        for key in [enter, escape] {
            try screen.click("bare")
            #expect(screen.strings.contains("Done"))
            #expect(try press(key, in: screen))
            #expect(!screen.strings.contains("Done"))
        }
    }

    @Test func escapeClosesADialogAndCancelsALegacyAlert() throws {
        let log = Log()
        let screen = Screen(Presentations(log: log), width: 300, height: 300)
        try screen.click("dialog")
        try press(escape, in: screen)
        #expect(!screen.strings.contains("Pick one"))
        try screen.click("legacy")
        try press(escape, in: screen)
        #expect(log.events == ["keep"])
    }
}
#endif
