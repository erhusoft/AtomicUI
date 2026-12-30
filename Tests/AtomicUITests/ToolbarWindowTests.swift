#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class ToolbarLog: @unchecked Sendable { var ran: [String] = [] }

private struct Page: View {
    let log: ToolbarLog
    var body: some View {
        Text("contenido")
            .toolbar {
                ToolbarItem(placement: .navigation) {
                    Button("Atrás") { log.ran.append("Atrás") }
                }
                ToolbarItem { Button("Compartir") { log.ran.append("Compartir") } }
            }
    }
}

private struct StatePage: View {
    @State private var on = false
    var body: some View {
        Text(on ? "encendido" : "apagado")
            .toolbar {
                ToolbarItem(placement: .primaryAction) { Toggle("Modo", isOn: $on) }
            }
    }
}

private struct GrowingPage: View {
    let title: String
    let other: Int
    var body: some View {
        Text("página \(other)").toolbar { ToolbarItem(placement: .primaryAction) { Text(title) } }
    }
}

private struct SearchPage: View {
    @State private var query: String
    let prompt: String?

    init(query: String, prompt: String? = nil) {
        _query = State(initialValue: query)
        self.prompt = prompt
    }

    var body: some View {
        let page = Text("buscando \(query.isEmpty ? "nada" : query)")
        if let prompt {
            page.searchable(text: $query, prompt: prompt)
        } else {
            page.searchable(text: $query)
        }
    }
}

@MainActor
private func texts(_ hosting: NSHostingView<some View>) -> [(String, Double, Double)] {
    guard let output = hosting.currentDisplayListOutput,
          let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items.compactMap {
        if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { return (string, Double($0.frame.x), Double($0.frame.y)) }
        return nil
    }
}

@MainActor @Suite(.serialized) struct ToolbarWindowTests {
    private func window(_ log: ToolbarLog) -> (NSWindow, NSHostingView<Page>) {
        let hosting = NSHostingView(rootView: Page(log: log))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        hosting.sceneBridgingOptions = .all
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
        return (window, hosting)
    }

    @Test func theToolbarItemsAreGatheredWithTheirPlacementsAndNotDrawnInTheView() {
        let (window, hosting) = window(ToolbarLog())
        defer { window.close() }
        #expect(hosting.toolbarEntries.map(\.placement) == [.navigation, .automatic])
        #expect(texts(hosting).map(\.0) == ["contenido"])
    }

    @Test func theWindowShowsANativeToolbarWithNavigationItemsBeforeTheTitle() throws {
        let (window, _) = window(ToolbarLog())
        defer { window.close() }
        let toolbar = try #require(window.toolbar)
        #expect(toolbar.items.map(\.itemIdentifier.rawValue) == ["atomic.toolbar.0", "atomic.toolbar.1"])
        #expect(toolbar.items.map(\.isNavigational) == [true, false])
    }

    @Test func anItemIsMeasuredAgainOnlyWhenItsContentChanges() throws {
        let hosting = NSHostingView(rootView: GrowingPage(title: "Uno", other: 0))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                              styleMask: [.titled, .closable, .resizable], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        hosting.sceneBridgingOptions = .all
        window.contentView = hosting
        defer { window.close() }
        // The items are only in place once the window is on the screen.
        window.orderFrontRegardless()
        hosting.layout()
        hosting.layout()
        let item = try #require(window.toolbar?.items.compactMap { $0.view as? NSHostingView<AnyView> }.first)
        #expect(texts(item).map(\.0) == ["Uno"])
        let width = item.frame.size.width
        // The toolbar moves its items when it takes them, and those are measured once more.
        for other in 1...3 {
            window.layoutIfNeeded()
            hosting.rootView = GrowingPage(title: "Uno", other: other)
            hosting.layout()
        }
        // Each time it is measured, it is held at the size that it came to.
        let held = try #require(item.constraints.first { $0.firstAttribute == .width })
        held.constant = 7
        hosting.rootView = GrowingPage(title: "Uno", other: 9)
        hosting.layout()
        #expect(texts(hosting).map(\.0) == ["página 9"])
        #expect(held.constant == 7)
        hosting.rootView = GrowingPage(title: "Uno bastante más largo", other: 9)
        hosting.layout()
        #expect(texts(item).map(\.0) == ["Uno bastante más largo"])
        #expect(held.constant > width * 2)
        #expect(item.frame.size.width == held.constant)
    }

    @Test func clickingAToolbarItemRunsItsAction() throws {
        let log = ToolbarLog()
        let (window, _) = window(log)
        defer { window.close() }
        let toolbar = try #require(window.toolbar)
        let item = try #require(toolbar.items.last)
        let view = try #require(item.view as? NSHostingView<AnyView>)
        view.layout()
        let title = try #require(texts(view).first { $0.0 == "Compartir" })
        let point = LayoutPoint(x: title.1 + 2, y: title.2 + 2)
        _ = view.graphHost?.send(.down(point, time: 0))
        _ = view.graphHost?.send(.up(point, time: 0.05))
        #expect(log.ran == ["Compartir"])
    }

    @Test func aToolbarItemBoundToTheViewsStateChangesIt() throws {
        let hosting = NSHostingView(rootView: StatePage())
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 400, height: 300),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        hosting.sceneBridgingOptions = .all
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
        #expect(texts(hosting).map(\.0).contains("apagado"))
        let item = try #require(window.toolbar?.items.last)
        let view = try #require(item.view as? NSHostingView<AnyView>)
        view.layout()
        let label = try #require(texts(view).first { $0.0 == "Modo" })
        let point = LayoutPoint(x: label.1 + 2, y: label.2 + 2)
        _ = view.graphHost?.send(.down(point, time: 0))
        _ = view.graphHost?.send(.up(point, time: 0.05))
        hosting.layout()
        hosting.layout()
        #expect(texts(hosting).map(\.0).contains("encendido"))
        let again = try #require(window.toolbar?.items.last?.view as? NSHostingView<AnyView>)
        again.layout()
        let label2 = try #require(texts(again).first { $0.0 == "Modo" })
        let point2 = LayoutPoint(x: label2.1 + 2, y: label2.2 + 2)
        _ = again.graphHost?.send(.down(point2, time: 1))
        _ = again.graphHost?.send(.up(point2, time: 1.05))
        again.layout()
        hosting.layout()
        hosting.layout()
        #expect(texts(hosting).map(\.0).contains("apagado"))
    }

    @Test func searchablePutsASearchFieldAtTheTrailingEndOfTheToolbar() throws {
        for (page, shown) in [(SearchPage(query: ""), "Search"), (SearchPage(query: "", prompt: "Find pages"), "Find pages"),
                              (SearchPage(query: "rojo"), "rojo")] {
            let hosting = NSHostingView(rootView: page)
            let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 500, height: 300),
                                  styleMask: [.titled], backing: .buffered, defer: true)
            window.isReleasedWhenClosed = false
            defer { window.close() }
            hosting.sceneBridgingOptions = .all
            window.contentView = hosting
            hosting.layout()
            let items = try #require(window.toolbar?.items)
            // The field comes after the flexible space, at the trailing end.
            #expect(items.first?.itemIdentifier == .flexibleSpace)
            let field = try #require(items.last?.view as? NSHostingView<AnyView>)
            field.layout()
            #expect(texts(field).map(\.0).contains(shown), "\(shown)")
            #expect(field.frame.width >= 160)
        }
    }

    @Test func aViewWithoutAToolbarLeavesTheWindowWithoutOne() {
        let hosting = NSHostingView(rootView: Text("sin barra"))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 100),
                              styleMask: [.titled], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        defer { window.close() }
        hosting.sceneBridgingOptions = .all
        window.contentView = hosting
        hosting.layout()
        #expect(window.toolbar == nil)
    }
}
#endif
