#if os(macOS)
import AppKit
import Foundation
import Observation
import Testing
import UniformTypeIdentifiers
@_spi(Host) @testable import AtomicCore
import AtomicKit
@_spi(Host) @testable import AtomicUI

@MainActor @Observable private final class Log {
    var lines: [String] = []
    var bump: (() -> Void)?
}

@MainActor private let log = Log()

private struct CountingApp: App {
    @State private var count = 0

    var body: some Scene {
        WindowGroup("Count \(count)", id: "main") {
            Text(verbatim: "shows \(count)").onAppear { log.bump = { count += 1 } }
        }
        .onChange(of: count) { old, new in log.lines.append("\(old) to \(new)") }
        .onChange(of: "same", initial: true) { log.lines.append("started") }
        .commands { CommandMenu("Menu") { Button("Item") {} } }
        if count > 1 { Window("Extra", id: "extra") { Text(verbatim: "extra") } }
    }
}

private struct Note: FileDocument {
    static var readableContentTypes: [UTType] { [.plainText] }
    var text = ""
    init(_ text: String = "") { self.text = text }
    init(configuration: ReadConfiguration) throws {
        text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
    }
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
        FileWrapper(regularFileWithContents: Data(text.utf8))
    }
}

/// The scenes of an app, their windows and what they put in the menus.
@MainActor @Suite(.serialized) struct SceneAndCommandTests {
    private func bar<S: Scene>(@SceneBuilder _ scene: () -> S) -> _MainMenu {
        let bar = _MainMenu(appName: "Sample")
        bar.scenes = scene()._sceneEntries()
        bar.update()
        return bar
    }

    private func titles(_ name: String, in bar: _MainMenu) -> [String]? {
        bar.menu.items.first { $0.submenu?.title == name }?.submenu?.items.map { $0.isSeparatorItem ? "-" : $0.title }
    }

    /// Waits for what the app does in its next turns.
    private func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<200 where !isDone() { try await Task.sleep(for: .milliseconds(10)) }
    }

    @Test func theScenesPutTheirItemsInTheMenus() throws {
        let bar = bar {
            WindowGroup("Alpha", id: "a") { Text("a") }
            WindowGroup("Beta", id: "b") { Text("b") }.keyboardShortcut("b", modifiers: [.command, .option])
            WindowGroup("For values", for: Int.self) { _ in Text("v") }
            Window("Solo", id: "s") { Text("s") }
            UtilityWindow("Tools", id: "u") { Text("u") }
            Settings { Text("set") }
        }
        let file = try #require(bar.menu.items.first { $0.submenu?.title == "File" }?.submenu)
        let new = try #require(file.items.first?.submenu)
        #expect(new.items.map(\.title) == ["New Alpha Window", "New Beta Window"])
        #expect(new.items.map(\.keyEquivalent) == ["n", "b"])
        #expect(titles("Sample", in: bar)?.contains("Settings…") == true)
        #expect(titles("Window", in: bar) == ["Minimize", "Zoom", "-", "Solo", "-", "Bring All to Front"])
        #expect(titles("View", in: bar) == ["Show Tools"])
    }

    @Test func anAppWithOneWindowHasNoFileMenu() {
        let bar = bar { Window("Solo", id: "s") { Text("s") } }
        #expect(titles("File", in: bar) == nil)
        #expect(titles("Window", in: bar)?.prefix(4) == ["Close", "Close All", "Minimize", "Zoom"])
    }

    @Test func theCommandsOfASceneCanBeTakenAway() {
        let removed = bar {
            WindowGroup("Alpha", id: "a") { Text("a") }
            Window("Solo", id: "s") { Text("s") }.commandsRemoved()
            Settings { Text("set") }.commandsReplaced { CommandMenu("Mine") { Button("X") {} } }
        }
        #expect(titles("Window", in: removed)?.contains("Solo") == false)
        #expect(titles("Sample", in: removed)?.contains("Settings…") == false)
        #expect(titles("Mine", in: removed) == ["X"])
        let all = bar {
            WindowGroup("Alpha", id: "a") { Text("a") }.commandsReplaced { CommandGroup(after: .newItem) { Button("After") {} } }
        }
        #expect(all.menu.items.compactMap(\.submenu?.title) == ["File", "View"])
        #expect(titles("File", in: all) == ["After"])
    }

    @Test func theCommandsWithANameAddTheirItems() {
        let bar = bar {
            WindowGroup("Alpha", id: "a") { Text("a") }.commands {
                SidebarCommands()
                InspectorCommands()
                ToolbarCommands()
                TextEditingCommands()
                TextFormattingCommands()
            }
        }
        #expect(titles("View", in: bar) == ["Show Toolbar", "Customize Toolbar…", "-", "Show Sidebar", "Show Inspector"])
        #expect(titles("Format", in: bar) == ["Font", "Text"])
        #expect(titles("Edit", in: bar)?.suffix(5) == ["Find", "Spelling and Grammar", "Substitutions", "Transformations", "Speech"])
    }

    @Test func theWindowsFollowTheStateOfTheApp() async throws {
        log.lines = []
        let registry = _SceneRegistry()
        let runner = _AppRunner(CountingApp())
        let window = try #require(runner.launch(in: registry).first)
        defer { registry.entries.compactMap(\.id).forEach { registry.dismissWindow(id: $0, value: nil) } }
        func strings() -> [String] {
            let hosting = window.nativeAppKitWindow?.contentView as? any _ShownStrings
            window.nativeAppKitWindow?.contentView?.layout()
            return hosting?._shownStrings ?? []
        }
        #expect(log.lines == ["started"] && window.title == "Count 0" && registry.entries.count == 1)
        #expect(strings() == ["shows 0"])
        let bump = try #require(log.bump)
        bump()
        try await wait { strings() == ["shows 1"] && log.lines.count == 2 }
        // An open window keeps the title it was made with, as in SwiftUI.
        #expect(log.lines == ["started", "0 to 1"] && window.title == "Count 0" && registry.entries[0].title == "Count 1")
        #expect(strings() == ["shows 1"])
        log.bump?()
        try await wait { registry.entries.count == 2 }
        #expect(registry.entries.map(\.id) == ["main", "extra"])
        registry.openWindow(id: "extra", value: nil)
        #expect(registry.isOpen(1))
    }

    @Test func aPlacementSaysWhereAWindowGoes() throws {
        let entries = Window("Placed", id: "p") { Text("p").frame(width: 200, height: 100) }
            .defaultWindowPlacement { content, context in
                #expect(content.sizeThatFits(.unspecified) == CGSize(width: 200, height: 100))
                #expect(context.defaultDisplay.bounds.width > 0)
                return WindowPlacement(x: 40, y: 60, width: 300, height: 150)
            }
            ._sceneEntries()
        let window = try #require(entries[0].makeWindow()).window.ensureNativeAppKitWindow()
        let frame = _WindowPlacing.frame(of: window, for: try #require(entries[0].placement))
        let screen = try #require(AppKit.NSScreen.main).frame
        #expect(window.contentRect(forFrameRect: frame).size == CGSize(width: 300, height: 150))
        #expect(frame.minX == screen.minX + 40 && frame.maxY == screen.maxY - 60)
    }

    @Test func aDocumentIsReadChangedAndWritten() throws {
        _DocumentController.reset()
        defer { _DocumentController.reset() }
        var shown: FileDocumentConfiguration<Note>?
        let group = DocumentGroup(newDocument: Note("new")) { file in
            shown = file
            return Text(verbatim: file.document.text)
        }
        let entry = try #require(group._entries().first)
        #expect(entry.kind == .document)
        let kinds = group.kind
        let open = try #require(kinds.make?() as? _OpenValue<Note>)
        let undo = UndoManager()
        open.undoManager = undo
        let hosting = NSHostingView(rootView: kinds.view(open, URL(fileURLWithPath: "/tmp/a.txt")))
        _ = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 100))
        #expect(shown?.document.text == "new" && shown?.isEditable == true && shown?.fileURL?.lastPathComponent == "a.txt")
        shown?.document.text = "changed"
        #expect(open.document.text == "changed")
        let written = try open.wrapper(for: .plainText, existing: nil)
        #expect(written.regularFileContents == Data("changed".utf8))
        undo.undo()
        #expect(open.document.text == "new")
        try open.read(FileDocumentReadConfiguration(contentType: .plainText, file: written))
        #expect(open.document.text == "changed")
        #expect(DocumentGroup(viewing: Note.self) { _ in Text("v") }.kind.make == nil)
    }

    @Test func anAlertOfTheAppHasItsButtonsAndMessage() throws {
        var pressed: [String] = []
        let alert = AlertScene("Careful", isPresented: .constant(false)) {
            Button("Go") { pressed.append("go") }
            Button("Cancel", role: .cancel) { pressed.append("cancel") }
        } message: {
            Text("It cannot be undone.")
        }
        let made = alert.makeAlert(try #require(alert._entries().first))
        #expect(made.alert.messageText == "Careful" && made.alert.informativeText == "It cannot be undone.")
        #expect(made.alert.buttons.map(\.title) == ["Go", "Cancel"])
        made.actions[1]()
        #expect(pressed == ["cancel"])
    }

    @Test func anAlertOfTheAppCarriesItsSeverityAndSuppression() throws {
        var suppressed = false
        let base = AlertScene("Careful", isPresented: .constant(false)) {
            Button("Go") {}
        } message: {
            Text("It matters.")
        }
        let scene = base.dialogSeverity(.critical)
            .dialogSuppressionToggle("Do not ask again", isSuppressed: Binding(get: { suppressed }, set: { suppressed = $0 }))
        // The modifiers reach the alert through the environment of its entry.
        let made = base.makeAlert(try #require(scene._sceneEntries().first))
        #expect(made.alert.alertStyle == .critical)
        #expect(made.alert.showsSuppressionButton)
        #expect(made.alert.suppressionButton?.title == "Do not ask again")
    }

    @Test @MainActor func aSceneAlertStaysAwayWhileItIsSuppressed() throws {
        var pressed: [String] = []
        var presented = true
        let base = AlertScene("Careful", isPresented: Binding(get: { presented }, set: { presented = $0 })) {
            Button("Go") { pressed.append("go") }
        }
        let scene = base.dialogSuppressionToggle("Do not ask again", isSuppressed: .constant(true))
        // What the presentation runs must leave the alert alone: the binding is already suppressed.
        base.run(try #require(scene._sceneEntries().first))
        #expect(!presented && pressed.isEmpty)
    }

    @Test func theDelegateOfTheAppHandsOverWhatItDoesNotDo() {
        final class Mine: NSObject, AppKit.NSApplicationDelegate {
            var isHidden = false
            func applicationDidHide(_ notification: Notification) { isHidden = true }
        }
        let mine = Mine(), registry = _SceneRegistry()
        let own = _AppDelegate(next: mine)
        own.registry = registry
        (own as any AppKit.NSApplicationDelegate).applicationDidHide?(Notification(name: AppKit.NSApplication.didHideNotification))
        #expect(mine.isHidden)
        registry.launch(Window("Only", id: "only") { Text("o") }.defaultLaunchBehavior(.suppressed)._sceneEntries())
        #expect(own.applicationShouldTerminateAfterLastWindowClosed(.shared))
        #expect(own.applicationShouldHandleReopen(.shared, hasVisibleWindows: false) && registry.isOpen(0))
        registry.dismissWindow(id: "only", value: nil)
    }

    @Test func anEventOpensAWindowOfASceneThatTakesIt() {
        let registry = _SceneRegistry()
        let scenes = TupleScene((
            WindowGroup("Other", id: "o") { Text("o") }.handlesExternalEvents(matching: ["other"]).defaultLaunchBehavior(.suppressed),
            WindowGroup("Main", id: "m") { Text("m") }.handlesExternalEvents(matching: ["sample"]).defaultLaunchBehavior(.suppressed)
        ))
        registry.launch(scenes._sceneEntries())
        #expect(!registry.prepare(forEvent: "nothing"))
        #expect(registry.prepare(forEvent: "sample://open"))
        #expect(!registry.isOpen(0) && registry.isOpen(1))
        registry.dismissWindow(id: "m", value: nil)
    }
}

@MainActor private protocol _ShownStrings { var _shownStrings: [String] { get } }

extension AtomicUI.NSHostingView: _ShownStrings {
    fileprivate var _shownStrings: [String] {
        presentedItems.compactMap { if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { string } else { nil } }
    }
}
#endif
