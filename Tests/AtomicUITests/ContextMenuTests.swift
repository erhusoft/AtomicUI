#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private struct Menus: View {
    let log: Log
    @State var name = "hello"
    @State private var sheet = false

    var body: some View {
        VStack(spacing: 8) {
            Text("name=\(name)")
            Button("row") { log.events.append("pressed") }
                .contextMenu {
                    Button("Open") { log.events.append("open") }
                    Button("Hidden") {}.disabled(true)
                    Button("Delete", role: .destructive) { log.events.append("delete") }
                }
            VStack {
                Text("outer")
                Text("inner").contextMenu { Button("Inner") {} }
            }
            .contextMenu { Button("Outer") {} }
            Text("plain")
            TextField("Name", text: $name)
            Button("show") { sheet = true }
                .sheet(isPresented: $sheet) { Text("sheet") }
        }
    }
}

@MainActor @Suite(.serialized) struct ContextMenuTests {
    private final class Opened {
        var menus: [(titles: [String], choose: (Int) -> Void)] = []
    }

    private func screen(_ log: Log, _ opened: Opened) -> Screen<Menus> {
        let screen = Screen(Menus(log: log), width: 260, height: 300)
        screen.hosting.optionMenuPresenter = { titles, _, choose in opened.menus.append((titles, choose)) }
        screen.hosting.pasteboard = NSPasteboard(name: NSPasteboard.Name("ContextMenuTests"))
        screen.hosting.pasteboard.clearContents()
        screen.settle()
        return screen
    }

    private func secondaryClick<V: View>(_ string: String, control: Bool = false, in screen: Screen<V>) throws {
        let text = try #require(screen.texts.last { $0.string == string })
        let location = screen.hosting.convert(NSPoint(x: text.x + 2, y: text.y + 2), to: nil)
        let event = try #require(NSEvent.mouseEvent(
            with: control ? .leftMouseDown : .rightMouseDown, location: location,
            modifierFlags: control ? .control : [], timestamp: 0, windowNumber: 0, context: nil, eventNumber: 0,
            clickCount: 1, pressure: 1))
        if control { screen.hosting.mouseDown(with: event) } else { screen.hosting.rightMouseDown(with: event) }
        screen.settle()
    }

    @Test func aSecondaryClickOpensTheMenuOfTheView() throws {
        let log = Log(), opened = Opened()
        let screen = screen(log, opened)
        try secondaryClick("row", in: screen)
        #expect(opened.menus.map(\.titles) == [["Open", "Delete"]])
        #expect(log.events.isEmpty)
        opened.menus[0].choose(1)
        try secondaryClick("row", control: true, in: screen)
        #expect(opened.menus.count == 2)
        try screen.click("row")
        #expect(log.events == ["delete", "pressed"])
        #expect(opened.menus.count == 2)
    }

    @Test func theInnermostMenuWins() throws {
        let opened = Opened()
        let screen = screen(Log(), opened)
        try secondaryClick("inner", in: screen)
        try secondaryClick("outer", in: screen)
        try secondaryClick("plain", in: screen)
        #expect(opened.menus.map(\.titles) == [["Inner"], ["Outer"]])
    }

    @Test func aTextFieldOffersToEdit() throws {
        let opened = Opened()
        let screen = screen(Log(), opened)
        try secondaryClick("hello", in: screen)
        #expect(opened.menus.last?.titles == ["Select All"])
        opened.menus.last?.choose(0)
        screen.settle()
        try secondaryClick("hello", in: screen)
        #expect(opened.menus.last?.titles == ["Cut", "Copy", "Select All"])
        opened.menus.last?.choose(0)
        screen.settle()
        #expect(screen.strings.contains("name="))
        #expect(screen.hosting.pasteboard.string(forType: .string) == "hello")
        try secondaryClick("Name", in: screen)
        #expect(opened.menus.last?.titles == ["Paste", "Select All"])
        opened.menus.last?.choose(0)
        screen.settle()
        #expect(screen.strings.contains("name=hello"))
    }

    @Test func whatIsBehindASheetHasNoMenu() throws {
        let opened = Opened()
        let screen = screen(Log(), opened)
        let row = try #require(screen.texts.last { $0.string == "row" })
        try screen.click("show")
        #expect(screen.strings.contains("sheet"))
        #expect(screen.hosting.graphHost?.secondaryClick(at: LayoutPoint(x: row.x + 2, y: row.y + 2)) == nil)
    }
}
#endif
