#if os(macOS)
import AppKit
import Observation
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Observable private final class Document {
    var isOpen = false
    var showsTools = false
    var ran: [String] = []
}

private struct ToolCommands: Commands {
    let document: Document
    var body: some Commands {
        CommandMenu("Tools") {
            Button("Measure") { document.ran.append("Measure") }
        }
    }
}

@MainActor @Suite(.serialized) struct MainMenuTests {
    /// The menu bar an app with this scene has.
    private func bar(_ document: Document) -> _MainMenu {
        let bar = _MainMenu(appName: "Sample")
        @CommandsBuilder func commands() -> some Commands {
            CommandGroup(replacing: .newItem) {
                Button(document.isOpen ? "Replace" : "New") { document.ran.append("New") }.keyboardShortcut("n")
                Button("Close Document") { document.ran.append("Close") }.keyboardShortcut("w").disabled(!document.isOpen)
                Divider()
            }
            CommandGroup(before: .saveItem) { Button("Save") { document.ran.append("Save") }.keyboardShortcut("s") }
            CommandGroup(after: .pasteboard) {
                Divider()
                Menu("Case") { Button("Upper") { document.ran.append("Upper") }.keyboardShortcut("U", modifiers: [.command, .option]) }
            }
            if document.showsTools { ToolCommands(document: document) }
        }
        bar.add { commands()._resolveCommands(into: &$0) }
        bar.update()
        return bar
    }

    private func items(_ title: String, in bar: _MainMenu) throws -> [NSMenuItem] {
        try #require(bar.menu.items.first { $0.submenu?.title == title }?.submenu).items
    }

    private func titles(_ items: [NSMenuItem]) -> [String] { items.map { $0.isSeparatorItem ? "-" : $0.title } }

    private func press(_ key: String, _ flags: NSEvent.ModifierFlags = .command, in bar: _MainMenu) throws -> Bool {
        let event = try #require(NSEvent.keyEvent(
            with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: 0, context: nil,
            characters: key, charactersIgnoringModifiers: key, isARepeat: false, keyCode: 0))
        return bar.menu.performKeyEquivalent(with: event)
    }

    private func settle(_ seconds: Double = 0.25) async throws { try await Task.sleep(for: .seconds(seconds)) }

    @Test func groupsGoIntoTheStandardMenus() throws {
        let bar = bar(Document())
        #expect(bar.menu.items.map { $0.submenu?.title } == ["Sample", "File", "Edit", "View", "Window", "Help"])
        #expect(titles(try items("File", in: bar)) == ["New", "Close Document", "-", "Save", "Close", "Close All"])
        #expect(titles(try items("Edit", in: bar)).prefix(11)
                == ["Undo", "Redo", "-", "Cut", "Copy", "Paste", "Delete", "Select All", "-", "Case"])
        let quit = try #require(try items("Sample", in: bar).last)
        #expect(quit.title == "Quit Sample" && quit.keyEquivalent == "q" && quit.action == #selector(NSApplication.terminate(_:)))
    }

    @Test func shortcutsPressTheCommands() throws {
        let document = Document()
        let bar = bar(document)
        #expect(try press("n", in: bar))
        #expect(try press("s", in: bar))
        #expect(try press("u", [.command, .option], in: bar))
        #expect(document.ran == ["New", "Save", "Upper"])
        #expect(try !press("k", in: bar))
    }

    @Test func aMenuFollowsTheStateWhenItIsAskedFor() async throws {
        let document = Document()
        let bar = bar(document)
        var file = try items("File", in: bar)
        #expect(!file[1].isEnabled && file[1].keyEquivalent == "w")
        #expect(file.last?.keyEquivalent == "w")

        document.isOpen = true
        try await settle()
        let menu = try #require(file[0].menu)
        bar.menuNeedsUpdate(menu)
        file = menu.items
        #expect(file[0].title == "Replace")
        #expect(file[1].keyEquivalent == "w" && file[1].action != nil)
        // The shortcut is the command's now, not the default Close item's.
        #expect(file.dropLast().last?.title == "Close" && file.dropLast().last?.keyEquivalent == "")
        #expect(try press("w", in: bar))
        #expect(document.ran == ["Close"])
    }

    @Test func aMenuOfTheAppsComesAndGoesWithTheState() async throws {
        let document = Document()
        let bar = bar(document)
        document.showsTools = true
        try await settle()
        #expect(bar.menu.items.map { $0.submenu?.title } == ["Sample", "File", "Edit", "View", "Tools", "Window", "Help"])
        let tools = try #require(bar.menu.items[4].submenu)
        bar.menuNeedsUpdate(tools)
        #expect(titles(tools.items) == ["Measure"])
        document.showsTools = false
        try await settle()
        #expect(bar.menu.items.count == 6)
    }

    @Test func whatAppKitAddsToAMenuStays() throws {
        let bar = bar(Document())
        let view = try #require(bar.menu.items.first { $0.submenu?.title == "File" }?.submenu)
        view.addItem(NSMenuItem(title: "From AppKit", action: nil, keyEquivalent: ""))
        bar.menuNeedsUpdate(view)
        bar.menuNeedsUpdate(view)
        #expect(titles(view.items).filter { $0 == "From AppKit" }.count == 1)
        #expect(titles(view.items).filter { $0 == "Save" }.count == 1)
    }
}
#endif
