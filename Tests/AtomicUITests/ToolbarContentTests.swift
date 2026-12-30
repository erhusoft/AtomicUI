#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct Counting: ToolbarContent {
    @State private var count = 0
    @Environment(\.isEnabled) private var isEnabled

    var body: some ToolbarContent {
        ToolbarItem(placement: .status) { Text("\(count) \(isEnabled)") }
        ToolbarItem { Button("Suma") { count += 1 } }
        if count > 1 { ToolbarItem { Text("más de uno") } }
    }
}

private struct Nested: ToolbarContent {
    let showsLast: Bool

    var body: some ToolbarContent {
        Group {
            Counting()
            if showsLast { ToolbarItem(placement: .cancellationAction) { Text("fin") } } else { ToolbarItemGroup { Text("otro") } }
        }
    }
}

private struct Arranged: View {
    var others = false

    var body: some View {
        Text("contenido").toolbar(id: "atomic.tests.arranged") {
            ToolbarItem(id: "uno") { Button("Uno") {} }
            ToolbarItem(id: "dos", showsByDefault: false) { Button("Dos") {} }
            ToolbarItem(id: "tres") { Button("Tres") {} }.defaultCustomization(.hidden)
            if others { ToolbarItem(id: "cuatro") { Label("Cuatro", systemImage: "star") } }
        }
    }
}

@MainActor @Suite(.serialized) struct ToolbarContentTests {
    private func shown<V: View>(_ view: V) -> (window: NSWindow, view: NSHostingView<V>) {
        let hosting = NSHostingView(rootView: view)
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 200),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        hosting.sizingOptions = []
        hosting.sceneBridgingOptions = .all
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
        return (window, hosting)
    }

    private func entry(_ placement: ToolbarItemPlacement, spacer: SpacerSizing? = nil) -> _ToolbarEntry {
        _ToolbarEntry(placement: placement, view: AnyView(EmptyView()), spacer: spacer)
    }

    private func titles(_ window: NSWindow) -> [String] {
        (window.toolbar?.items ?? []).compactMap { item in item.view.flatMap { _accessibilityTitle(of: $0) } }
    }

    @Test func theItemsGoWhereTheOnesOfTheSystemDo() {
        // As measured in the windows of the system.
        func order(_ placements: ToolbarItemPlacement...) -> [_ToolbarArrangement.Item] {
            _ToolbarArrangement(placements.map { entry($0) }).items
        }
        #expect(order(.automatic, .primaryAction, .secondaryAction, .principal, .navigation)
                == [.entry(2), .entry(3), .flexibleSpace, .entry(0), .entry(1), .entry(4)])
        #expect(order(.confirmationAction, .cancellationAction, .destructiveAction, .status, .automatic)
                == [.entry(2), .entry(3), .flexibleSpace, .entry(1), .entry(0), .entry(4)])
        #expect(order(.navigation, .cancellationAction, .automatic, .primaryAction, .navigation)
                == [.entry(1), .entry(0), .entry(2), .entry(3), .entry(4)])
        #expect(order(.principal, .secondaryAction, .status, .secondaryAction)
                == [.entry(1), .entry(3), .entry(0), .entry(2)])
        #expect(_ToolbarArrangement([entry(.automatic), entry(.automatic, spacer: .fixed), entry(.automatic)]).items
                == [.entry(0), .space, .entry(2)])
        let some = _ToolbarArrangement([entry(.principal), entry(.navigation), entry(.destructiveAction)])
        #expect(some.centered == [0])
        #expect(some.navigational == [1])
    }

    @Test func theItemsOfAColumnStayOverIt() {
        func entry(_ placement: ToolbarItemPlacement, in column: Int?, isToggle: Bool = false) -> _ToolbarEntry {
            var made = self.entry(placement)
            (made.column, made.isSidebarToggle) = (column, isToggle)
            return made
        }
        let toggle = entry(.automatic, in: 0, isToggle: true)
        #expect(_ToolbarArrangement([toggle, entry(.principal, in: nil), entry(.navigation, in: nil)], sidebar: true).items
                == [.entry(0), .separator(0), .entry(1), .flexibleSpace, .entry(2)])
        let three = [entry(.primaryAction, in: nil), entry(.primaryAction, in: 1), entry(.principal, in: 0), toggle]
        #expect(_ToolbarArrangement(three, sidebar: true).items
                == [.entry(3), .entry(2), .separator(0), .entry(1), .separator(1), .entry(0)])
        // Those of a sidebar that is closed stay, before the title.
        let closed = _ToolbarArrangement([toggle, entry(.automatic, in: 0), entry(.navigation, in: nil)], sidebar: false)
        #expect(closed.items == [.entry(0), .entry(1), .entry(2)])
        #expect(closed.navigational == [0, 1, 2])
    }

    @Test func theToolbarFollowsTheSidebarOfASplitView() throws {
        func columns(_ visibility: NavigationSplitViewVisibility) -> some View {
            NavigationSplitView(columnVisibility: .constant(visibility)) {
                Text("Lado").navigationSplitViewColumnWidth(200).navigationTitle("Barra")
            } detail: {
                Text("Detalle").navigationTitle("Mapa").toolbar { ToolbarItem(placement: .navigation) { Button("Atrás") {} } }
            }
        }
        let (window, view) = shown(columns(.all))
        defer { window.close() }
        #expect(titles(window) == ["Hide Sidebar", "Atrás"])
        #expect(window.title == "Mapa")
        #expect(window.toolbar?.items.contains { $0 is NSTrackingSeparatorToolbarItem } == true)
        view.rootView = columns(.detailOnly)
        view.layout()
        view.layout()
        #expect(titles(window) == ["Show Sidebar", "Atrás"])
        #expect(window.toolbar?.items.contains { $0 is NSTrackingSeparatorToolbarItem } == false)
    }

    @Test func theFieldOfASearchIsTheLastItem() {
        var search = entry(.primaryAction)
        search.isSearch = true
        #expect(_ToolbarArrangement([search, entry(.automatic)]).items == [.entry(1), .flexibleSpace, .entry(0)])
        #expect(_ToolbarArrangement([search]).items == [.flexibleSpace, .entry(0)])
    }

    @Test func theItemsOfAViewGoBeforeThoseOfTheViewsInIt() {
        let (window, view) = shown(Text("a").toolbar { ToolbarItem { Text("dentro") } }.toolbar { ToolbarItem { Text("fuera") } })
        defer { window.close() }
        #expect(view.toolbarEntries.count == 2)
        #expect(titles(window) == ["fuera", "dentro"])
    }

    @Test func aTypeOfTheAppHasStateAndReadsTheEnvironment() throws {
        let (window, view) = shown(Text("a").toolbar { Counting() }.disabled(false))
        defer { window.close() }
        #expect(titles(window) == ["0 true", "Suma"])
        for _ in 0..<2 {
            let button = try #require(window.toolbar?.items.compactMap { $0.view as? NSHostingView<AnyView> }.last)
            let pressed = button.presentedItems.compactMap { item -> HitRegion? in
                guard case let .hitRegion(region)? = item.content, region.kind == .press else { return nil }
                return region
            }
            try #require(pressed.first).action()
            view.layout()
            view.layout()
        }
        #expect(titles(window) == ["2 true", "Suma", "más de uno"])
    }

    @Test func groupsAndConditionsAreMadeOfTheirItems() {
        let (one, _) = shown(Text("a").toolbar { Nested(showsLast: true) })
        defer { one.close() }
        #expect(titles(one) == ["0 true", "fin", "Suma"])
        let (other, _) = shown(Text("a").toolbar { Nested(showsLast: false) })
        defer { other.close() }
        #expect(titles(other) == ["0 true", "Suma", "otro"])
    }

    @Test func hiddenItemsAreNotThere() {
        let (window, _) = shown(Text("a").toolbar {
            ToolbarItem { Text("uno") }
            ToolbarItem { Text("dos") }.hidden()
            ToolbarItem { Text("tres") }.hidden(false)
        })
        defer { window.close() }
        #expect(titles(window) == ["uno", "tres"])
    }

    @Test func aToolbarWithANameCanBeArrangedByTheUser() throws {
        let key = "NSToolbar Configuration atomic.tests.arranged"
        UserDefaults.standard.removeObject(forKey: key)
        defer { UserDefaults.standard.removeObject(forKey: key) }
        let (window, view) = shown(Arranged())
        defer { window.close() }
        let toolbar = try #require(window.toolbar)
        #expect(toolbar.identifier == "atomic.tests.arranged")
        #expect(toolbar.allowsUserCustomization)
        #expect(titles(window) == ["Uno"])
        let allowed = toolbar.delegate?.toolbarAllowedItemIdentifiers?(toolbar).map(\.rawValue) ?? []
        #expect(allowed == ["atomic.toolbar.uno", "atomic.toolbar.dos", "atomic.toolbar.tres",
                            "NSToolbarSpaceItem", "NSToolbarFlexibleSpaceItem"])
        toolbar.insertItem(withItemIdentifier: .init("atomic.toolbar.dos"), at: 0)
        // A new item joins the ones the user has put.
        view.rootView = Arranged(others: true)
        view.layout()
        view.layout()
        #expect(titles(window) == ["Dos", "Uno", "Cuatro"])
        #expect(toolbar.items.map(\.label) == ["Dos", "Uno", "Cuatro"])
    }

    @Test func theItemsOfAnAccessoryBarAreUnderTheToolbar() throws {
        let (window, _) = shown(Text("a").toolbar {
            ToolbarItem { Text("arriba") }
            ToolbarItem(placement: .accessoryBar(id: "x")) { Button("Uno") {} }
            ToolbarItem(placement: .accessoryBar(id: "y")) { Text("Otra") }
            ToolbarItem(placement: .accessoryBar(id: "x")) { Button("Dos") {} }
        })
        defer { window.close() }
        #expect(titles(window) == ["arriba"])
        let bars = window.titlebarAccessoryViewControllers
        #expect(bars.map(\.layoutAttribute) == [.bottom, .bottom])
        #expect(bars.map { $0.view.frame.height == 28 } == [true, true])
        #expect(bars.map { $0.view.accessibilityChildren()?.count } == [2, 1])
    }

    @Test func toolbarColorSchemeAppliesToWindowToolbarAndAccessoryBars() throws {
        let (window, _) = shown(
            Text("content")
                .toolbar {
                    ToolbarItem { Button("Action") {} }
                    ToolbarItem(placement: .accessoryBar(id: "sub")) { Text("Sub") }
                }
                .toolbarColorScheme(.dark, for: .windowToolbar)
                .toolbarColorScheme(.light, for: .accessoryBar(id: "sub"))
        )
        defer { window.close() }
        let itemView = try #require(window.toolbar?.items.first?.view)
        #expect(itemView.appearance?.name == .darkAqua)
        let accessoryView = try #require(window.titlebarAccessoryViewControllers.first?.view)
        #expect(accessoryView.appearance?.name == .aqua)
    }

    @Test func genericTransferableNavigationDocumentSetsWindowRepresentedURL() throws {
        func attach<D: Transferable>(_ document: D) -> some View {
            Text("doc").navigationDocument(document)
        }
        let url = URL(fileURLWithPath: "/tmp/atomic-doc.txt")
        let (window, _) = shown(attach(url))
        defer { window.close() }
        #expect(window.representedURL == url)
    }
}
#endif
