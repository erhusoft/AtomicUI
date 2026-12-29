#if os(macOS)
import AppKit
import Testing
import UniformTypeIdentifiers
@_spi(Host) @testable import AtomicUI
@_spi(Host) @testable import AtomicCore

private final class Log: @unchecked Sendable {
    var lines: [String] = []
    var menus: [[_MenuEntry]] = []
}

@MainActor private func items(_ content: some View) throws -> [NSMenuItem] {
    let log = Log()
    let screen = Screen(Menu("open") { content }, width: 200, height: 60)
    screen.hosting.actionMenuPresenter = { log.menus.append($0) }
    screen.settle()
    try screen.click("open")
    return _nativeMenuItems(for: try #require(log.menus.first))
}

@MainActor @Suite(.serialized) struct MenuVariantsServicesAndFocusTests {
    // MARK: Menus

    @Test func anAlternateItemTakesTheKeysOfTheOneBefore() throws {
        let made = try items(Group {
            Button("Close") {}.keyboardShortcut("w").modifierKeyAlternate(.option) { Button("Close All") {} }
            Button("Plain") {}.modifierKeyAlternate(.shift) {
                Button("One") {}
                Text("Two")
            }
            Button("Last") {}
        })
        #expect(made.map(\.title) == ["Close", "Close All", "Plain", "One", "Two", "Last"])
        #expect(made.map(\.isAlternate) == [false, true, false, true, true, false])
        #expect(made[1].keyEquivalent == "w" && made[1].keyEquivalentModifierMask == [.command, .option])
        #expect(made[3].keyEquivalent.isEmpty && made[3].keyEquivalentModifierMask == .shift)
        #expect(!made[4].isEnabled)
    }

    @Test func aTextThatIsAnItemShowsItsBadge() throws {
        let made = try items(Group {
            Text("Text").badge(3)
            Button("Button") {}.badge(4)
            Text("Other")
        })
        #expect(made.map(\.title) == ["Text", "Button", "Other"])
        #expect(made.map { $0.badge?.itemCount } == [3, 4, nil] && !made[0].isEnabled)
    }

    @Test func anAlternateOutsideAMenuIsOnlyThereWithItsKeys() {
        let screen = Screen(Text("one").modifierKeyAlternate(.option) { Text("two") })
        #expect(screen.strings == ["one"])
    }

    @Test func theOptionsOfAPaletteShowTheirSelectionAsAsked() throws {
        func palette(_ effect: PaletteSelectionEffect) throws -> [NSMenuItem] {
            let made = try items(Picker("p", selection: .constant(1)) {
                Label("heart", systemImage: "heart").tag(1)
                Label("star", systemImage: "star").tag(2)
            }.pickerStyle(.palette).paletteSelectionEffect(effect))
            return try #require(made.first?.submenu).items
        }
        let normal = try palette(.automatic)
        #expect(normal.map(\.state) == [.on, .off] && normal.allSatisfy { $0.image != nil })
        let filled = try palette(.symbolVariant(.fill))
        #expect(filled.map(\.state) == [.on, .off] && filled.allSatisfy { $0.image == nil })
        // The description of an image of a symbol names it.
        func name(_ image: AppKit.NSImage?) -> String {
            image?.description.split(whereSeparator: { " <>\n".contains($0) }).last { $0.contains("heart") || $0.contains("star") }
                .map(String.init) ?? image?.description ?? ""
        }
        #expect(name(filled[0].onStateImage).contains("heart.fill") && !name(filled[0].offStateImage).contains("fill"))
        let own = try palette(.custom)
        #expect(own.allSatisfy { $0.image == nil && name($0.onStateImage) == name($0.offStateImage) })
        #expect(name(own[1].offStateImage).contains("star"))
    }

    // MARK: Pasteboard and services

    @Test func theServicesTakeAndGiveWhatTheViewWithTheKeyboardSays() async throws {
        let log = Log()
        let stage = Stage(VStack {
            Text("inside").focusable()
                .exportableToServices(["given"], onEdit: { log.lines.append("edited \($0)"); return true })
                .importsItemProviders([.png]) { log.lines.append("image \($0.count)"); return true }
            Text("other").focusable()
        })
        let text = AppKit.NSPasteboard.PasteboardType.string, png = AppKit.NSPasteboard.PasteboardType.png
        #expect(stage.hosting.validRequestor(forSendType: text, returnType: nil) == nil)
        try stage.click("inside")
        stage.settle()
        #expect(stage.hosting.validRequestor(forSendType: text, returnType: nil) != nil)
        #expect(stage.hosting.validRequestor(forSendType: text, returnType: text) != nil)
        #expect(stage.hosting.validRequestor(forSendType: nil, returnType: png) != nil)
        #expect(stage.hosting.validRequestor(forSendType: png, returnType: nil) == nil)
        let board = AppKit.NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(stage.hosting.writeSelection(to: board, types: [text]))
        #expect(board.string(forType: text) == "given")
        board.clearContents()
        board.setData(Data([1, 2]), forType: png)
        #expect(stage.hosting.readSelection(from: board) && log.lines == ["image 1"])
        board.clearContents()
        board.setString("back", forType: text)
        #expect(stage.hosting.readSelection(from: board))
        try await stage.wait { log.lines.count == 2 }
        #expect(log.lines.last == "edited [\"back\"]")
        try stage.click("other")
        stage.settle()
        #expect(stage.hosting.validRequestor(forSendType: text, returnType: nil) == nil)
    }

    @Test func aFieldGivesItsSelectionToTheServices() throws {
        var text = "hello"
        let stage = Stage(TextField("t", text: Binding(get: { text }, set: { text = $0 })))
        try stage.type("\t")
        let string = AppKit.NSPasteboard.PasteboardType.string
        #expect(stage.hosting.validRequestor(forSendType: string, returnType: string) != nil)
        let board = AppKit.NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        #expect(stage.hosting.writeSelection(to: board, types: [string]) && board.string(forType: string) == "hello")
        board.clearContents()
        board.setString("HELLO", forType: string)
        #expect(stage.hosting.readSelection(from: board) && text == "HELLO")
    }

    @Test func thePasteButtonOnlyWorksWithSomethingOfItsTypes() throws {
        let never = UTType(exportedAs: "test.scratch.never")
        #expect(!_Pasteboards.has([never]))
        let board = AppKit.NSPasteboard.withUniqueName()
        defer { board.releaseGlobally() }
        board.setString("x", forType: .string)
        #expect(_Pasteboards.has([.plainText], in: board) && !_Pasteboards.has([.image], in: board))
        #expect(_Pasteboards.providers(of: [.text], in: board).count == 1)
        #expect(_Pasteboards.providers(of: [.image], in: board).isEmpty)
        let screen = AccessibleScreen(PasteButton(supportedContentTypes: [never]) { _ in })
        #expect(try screen.element("Paste").isAccessibilityEnabled() == false)
    }

    // MARK: Focus

    private struct Scoped: View {
        @Namespace var scope
        @State var a = ""
        @State var b = ""
        @FocusState var isInA: Bool
        @FocusState var isInB: Bool
        @Environment(\.resetFocus) var resetFocus

        var body: some View {
            VStack {
                TextField("a", text: $a).focused($isInA)
                TextField("b", text: $b).focused($isInB).prefersDefaultFocus(in: scope)
                Text("a \(isInA ? "yes" : "no") b \(isInB ? "yes" : "no")")
                Text("reset")._onPress { resetFocus(in: scope) }
            }
            .focusScope(scope)
        }
    }

    @Test func theViewThatAsksForItStartsWithTheKeyboardAndGetsItBack() throws {
        let stage = Stage(Scoped())
        #expect(stage.strings.contains("a no b yes"))
        try stage.type("\t")
        #expect(stage.strings.contains("a yes b no"))
        try stage.click("reset")
        stage.settle()
        #expect(stage.strings.contains("a no b yes"))
    }

    private struct UnscopedDefaultFocus: View {
        @Namespace var attachedScope
        @Namespace var foreignScope
        @State var a = ""
        @State var b = ""
        @FocusState var isInA: Bool
        @FocusState var isInB: Bool

        var body: some View {
            VStack {
                TextField("a", text: $a).focused($isInA).prefersDefaultFocus(in: foreignScope)
                TextField("b", text: $b).focused($isInB).prefersDefaultFocus(in: attachedScope)
                Text("a \(isInA ? "yes" : "no") b \(isInB ? "yes" : "no")")
            }
            .focusScope(attachedScope)
        }
    }

    @Test func prefersDefaultFocusOnlyActivatesInsideMatchingFocusScope() {
        let stage = Stage(UnscopedDefaultFocus())
        #expect(stage.strings.contains("a no b yes"))
    }

    // MARK: Typing in a list

    private struct Named: View {
        let name: String
        var body: some View { HStack { Image(systemName: "star"); Text(name) } }
    }

    @Test func theTextOfARowIsFoundInIt() {
        #expect(typeSelectText(of: Named(name: "Pear")) == "Pear")
        #expect(typeSelectText(of: AnyView(Label("Apple", systemImage: "star").padding())) == "Apple")
        #expect(typeSelectText(of: Text("shown").typeSelectEquivalent("found").padding()) == "found")
        #expect(typeSelectText(of: Text("shown").typeSelectEquivalent(nil as Text?)) == nil)
        #expect(typeSelectText(of: Image(systemName: "star")) == nil)
    }

    @Test func typingFindsTheNextRowThatStartsSo() {
        let names = ["Apple", "Apricot", "\u{c1}lamo", "Banana", "B 2"], typed = _TypedRows()
        var now = Date()
        func find(_ letters: String, from current: Int?, after seconds: Double = 0.1) -> Int? {
            now += seconds
            return typed.find(letters, from: current, count: names.count, title: { names[$0] }, now: now)
        }
        #expect(find("a", from: nil) == 0)
        #expect(find("p", from: 0) == 0 && find("r", from: 0) == 1)
        #expect(find("a", from: 1, after: 2) == 2)
        #expect(find("b", from: 2, after: 2) == 3)
        #expect(find("b", from: 3, after: 2) == 4)
        #expect(find("a", from: 4, after: 2) == 0)
        #expect(find("b", from: 0, after: 2) == 3 && find(" ", from: 3) == 4)
        #expect(find(" ", from: 0, after: 2) == nil)
        #expect(find("z", from: 0, after: 2) == nil)
    }

    private struct Fruit: Identifiable { let id: Int, name: String }

    private struct Fruits: View {
        let isTable: Bool
        @State var chosen: Int?
        private let fruits = [Fruit(id: 1, name: "Apple"), Fruit(id: 2, name: "Pear"), Fruit(id: 3, name: "Plum")]

        var body: some View {
            VStack {
                Text("chosen \(chosen ?? 0)")
                if isTable {
                    Table(fruits, selection: $chosen) {
                        TableColumn("Name") { Text($0.name) }
                        TableColumn("Number") { Text("\($0.id)") }
                    }
                } else {
                    List(fruits, selection: $chosen) { Named(name: $0.name) }
                }
            }
        }
    }

    @Test(arguments: [false, true]) func typingChoosesARow(isTable: Bool) throws {
        let stage = Stage(Fruits(isTable: isTable), height: 320)
        try stage.click("Apple")
        #expect(stage.strings.contains("chosen 1"))
        try stage.type("pl")
        #expect(stage.strings.contains("chosen 3"))
    }

    // MARK: Windows

    @Test func aWindowTakesTheEventsItsViewsPrefer() {
        let registry = _SceneRegistry()
        registry.launch(TupleScene((
            Window("One", id: "one") { Text("1").handlesExternalEvents(preferring: ["first"], allowing: []) },
            Window("Two", id: "two") { Text("2").handlesExternalEvents(preferring: ["second"], allowing: ["*"]) }
                .defaultLaunchBehavior(.presented)
        ))._sceneEntries())
        defer { ["one", "two"].forEach { registry.dismissWindow(id: $0, value: nil) } }
        #expect(registry.isOpen(0) && registry.isOpen(1))
        #expect(registry.window(forEvent: "first://a") == 0)
        #expect(registry.window(forEvent: "second://a") == 1)
        #expect(registry.window(forEvent: "third://a") == 1)
    }

    @Test func aViewSaysTheStyleOfTheWindowsItOpens() throws {
        var action: OpenWindowAction?
        struct Reader: View {
            @Environment(\.openWindow) var openWindow
            let read: (OpenWindowAction) -> Void
            var body: some View { let _ = read(openWindow); Text("r") }
        }
        _ = Screen(Reader { action = $0 }.presentedWindowStyle(.hiddenTitleBar).presentedWindowToolbarStyle(.unifiedCompact(showsTitle: false)))
        let styles = try #require(action).styles
        let registry = _SceneRegistry()
        registry.launch(Window("W", id: "w") { Text("w") }.defaultLaunchBehavior(.suppressed)._sceneEntries())
        defer { registry.dismissWindow(id: "w", value: nil) }
        registry.openWindow(id: "w", value: nil, styles: styles)
        let window = try #require(registry.nativeWindow(0))
        #expect(window.titleVisibility == .hidden && window.titlebarAppearsTransparent)
        #expect(window.toolbarStyle == .unifiedCompact)
    }

    @Test func aToolbarCanHideInFullScreen() throws {
        let stage = Stage(Text("a").windowToolbarFullScreenVisibility(.onHover))
        stage.hosting.sceneBridgingOptions = .all
        stage.settle()
        let delegate = try #require(stage.window.delegate)
        let options = delegate.window?(stage.window, willUseFullScreenPresentationOptions: [.fullScreen, .autoHideMenuBar])
        #expect(options?.contains(.autoHideToolbar) == true)
        #expect(Stage(Text("a")).window.delegate == nil)
    }

    // MARK: Tabs and environment

    @Test func theSidebarOfTheTabsShowsItsParts() {
        let screen = Screen(TabView {
            Tab("One", systemImage: "star") { Text("page") }
            Tab("Two", systemImage: "heart") { Text("page 2") }
        }
        .tabViewStyle(.sidebarAdaptable)
        .tabViewSidebarHeader { Text("head") }.tabViewSidebarFooter { Text("foot") }.tabViewSidebarBottomBar { Text("bar") },
        width: 500, height: 300)
        let y = Dictionary(screen.texts.map { ($0.string, $0.y) }, uniquingKeysWith: { a, _ in a })
        #expect(y["head"]! < y["One"]! && y["Two"]! < y["foot"]! && y["foot"]! < y["bar"]! && y["bar"]! > 250)
    }

    private struct Values: View {
        @Environment(\.keyboardShortcut) var shortcut
        @Environment(\.backgroundMaterial) var material
        @Environment(\.contentTransition) var transition
        @Environment(\.writingToolsBehavior) var writing
        @Environment(\.toolbarLabelStyle) var toolbar
        @Environment(\.documentConfiguration) var document
        @Environment(\.isPresented) var isPresented
        let read: ([String]) -> Void

        var body: some View {
            let _ = read([
                shortcut.map { "\($0.key.character)" } ?? "-", material.map { "\($0.thickness)" } ?? "-",
                transition == .numericText() ? "numeric" : "-", writing == .limited ? "limited" : "-",
                toolbar == nil ? "-" : "toolbar", document?.fileURL?.lastPathComponent ?? "-", "\(isPresented)"
            ])
            Text("v")
        }
    }

    @Test func theEnvironmentTellsWhatIsAround() {
        var read: [String] = []
        let values = Values { read = $0 }
        _ = Screen(values)
        #expect(read == ["-", "-", "-", "-", "-", "-", "false"])
        _ = Screen(Button {} label: { values }.keyboardShortcut("k").background(.thinMaterial)
            .contentTransition(.numericText()).writingToolsBehavior(.limited))
        #expect(read == ["k", "thin", "numeric", "limited", "-", "-", "false"])
        _ = Screen(values.environment(\._isPresented, true))
        #expect(read[6] == "true")
        _ = Screen(values.background(.regularMaterial, in: Circle()).background(Color.red))
        #expect(read[1] == "regular")
        _ = Screen(values.environment(\._documentConfiguration, DocumentConfiguration(isEditable: true, fileURL: URL(fileURLWithPath: "/tmp/a.txt"))))
        #expect(read[5] == "a.txt")
    }

    @Test func aContentTransitionOfTheEnvironmentReachesWhatIsDrawn() {
        let screen = Screen(Text("1").environment(\.contentTransition, .opacity))
        #expect(screen.hosting.presentedItems.contains { $0.contentTransition == .opacity })
    }
}
#endif
