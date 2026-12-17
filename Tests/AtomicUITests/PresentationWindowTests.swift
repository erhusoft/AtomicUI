#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log {
    var events: [String] = []
}

private struct SheetBody: View {
    let total: Int
    let add: () -> Void
    @Environment(\.dismiss) private var dismiss
    @State private var nested = false

    var body: some View {
        VStack {
            Text("sheet sees \(total)")
            Button("add", action: add)
            Button("more") { nested = true }
            Button("done") { dismiss() }
        }
        .sheet(isPresented: $nested) { Button("nested close") { nested = false } }
    }
}

private struct Sheets: View {
    let log: Log
    @State private var total = 0
    @State private var shown = false

    var body: some View {
        VStack {
            Button("under \(total)") { total += 100 }
            // The presenter is small and inside a scroll view: the sheet still belongs to the window.
            ScrollView {
                Button("open") { shown = true }
                    .sheet(isPresented: $shown, onDismiss: { log.events.append("dismissed") }) {
                        SheetBody(total: total) { total += 1 }
                    }
            }
            .frame(width: 60, height: 30)
            Spacer()
        }
    }
}

private struct Alerts: View {
    let log: Log
    @State private var old = false
    @State private var new = false
    @State private var bare = false
    @State private var dialog = false

    var body: some View {
        VStack {
            Button("old") { old = true }
                .alert(isPresented: $old) {
                    Alert(title: Text("Remove?"), message: Text("No way back"),
                          primaryButton: .destructive(Text("Remove")) { },
                          secondaryButton: .cancel())
                }
            Button("new") { new = true }
                .alert("Save changes?", isPresented: $new) {
                    Button("Save") { log.events.append("save") }
                    Button("Discard") { log.events.append("discard") }
                } message: {
                    Text("They are not saved")
                }
            Button("bare") { bare = true }
                .alert("Done", isPresented: $bare) { }
            Button("dialog") { dialog = true }
                .confirmationDialog("Pick one", isPresented: $dialog) {
                    Button("First") { log.events.append("first") }
                }
            Spacer()
        }
    }
}

private struct Item: Identifiable {
    let id: Int
}

private struct ItemSheet: View {
    @State private var item: Item?

    var body: some View {
        VStack {
            Button("show seven") { item = Item(id: 7) }
            Spacer()
        }
        .sheet(item: $item) { shown in
            Button("item \(shown.id)") { item = nil }
        }
    }
}

private struct Typing: View {
    @State private var name = ""
    @State private var shown = false

    var body: some View {
        VStack {
            TextField("Name", text: $name)
            Button("open") { shown = true }
            Text("typed \(name)")
            Spacer()
        }
        .sheet(isPresented: $shown) { Text("in the way") }
    }
}

@MainActor @Suite(.serialized) struct PresentationWindowTests {
    private func screen<V: View>(_ view: V) -> Screen<V> {
        Screen(view, width: 320, height: 300)
    }

    @Test func aSheetCoversTheWindowUntilItIsDismissed() throws {
        let log = Log()
        let screen = screen(Sheets(log: log))
        let under = try #require(screen.texts.first { $0.string == "under 0" })
        #expect(!screen.strings.contains("done"))
        try screen.click("open")
        let done = try #require(screen.texts.first { $0.string == "done" })
        #expect(abs(done.x + 16 - 160) < 20 && done.y > 130)
        // What is behind does not answer.
        screen.click(x: under.x + 2, y: under.y + 2)
        #expect(screen.strings.contains("under 0"))
        // The content follows the state of its presenter.
        try screen.click("add")
        #expect(screen.strings.contains("sheet sees 1") && screen.strings.contains("under 1"))
        try screen.click("more")
        try screen.click("nested close")
        #expect(!screen.strings.contains("nested close") && log.events.isEmpty)
        try screen.click("done")
        screen.settle()
        #expect(!screen.strings.contains("done") && log.events == ["dismissed"])
        screen.click(x: under.x + 2, y: under.y + 2)
        #expect(screen.strings.contains("under 101"))
    }

    @Test func anAlertRunsTheChosenButtonAndCloses() throws {
        let log = Log()
        let screen = screen(Alerts(log: log))
        try screen.click("old")
        #expect(screen.strings.contains("Remove?") && screen.strings.contains("No way back"))
        screen.click(x: 3, y: 3)
        #expect(screen.strings.contains("Remove?"))
        try screen.click("Cancel")
        #expect(!screen.strings.contains("Remove?"))
        try screen.click("new")
        #expect(screen.strings.contains("Save changes?") && screen.strings.contains("They are not saved"))
        try screen.click("Discard")
        #expect(!screen.strings.contains("Save changes?") && log.events == ["discard"])
        try screen.click("bare")
        try screen.click("OK")
        #expect(!screen.strings.contains("Done"))
    }

    @Test func aDialogAlsoClosesWithAClickOutside() throws {
        let log = Log()
        let screen = screen(Alerts(log: log))
        try screen.click("dialog")
        #expect(screen.strings.contains("Pick one"))
        screen.click(x: 3, y: 3)
        #expect(!screen.strings.contains("Pick one") && log.events.isEmpty)
        try screen.click("dialog")
        try screen.click("First")
        #expect(!screen.strings.contains("Pick one") && log.events == ["first"])
    }

    @Test func aSheetForAnItemShowsIt() throws {
        let screen = screen(ItemSheet())
        try screen.click("show seven")
        try screen.click("item 7")
        #expect(!screen.strings.contains("item 7"))
    }

    @Test func aFieldBehindASheetLosesTheKeyboard() throws {
        let screen = screen(Typing())
        let field = try #require(screen.texts.first { $0.string == "Name" })
        screen.click(x: field.x + 2, y: field.y + 2)
        _ = screen.hosting.graphHost?.send(.insert("a"))
        screen.settle()
        try screen.click("open")
        _ = screen.hosting.graphHost?.send(.insert("b"))
        screen.settle()
        #expect(screen.strings.contains("typed a"))
    }
}
#endif
