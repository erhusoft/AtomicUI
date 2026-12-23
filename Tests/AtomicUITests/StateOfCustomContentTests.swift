#if os(macOS)
import AppKit
import Observation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

#Preview { Text("a") }
#Preview("con nombre", traits: .sizeThatFitsLayout, .fixedLayout(width: 10, height: 20)) {
    @Previewable @State var isOn = false
    Toggle("a", isOn: $isOn)
}

extension EnvironmentValues { @Entry fileprivate var sign = "sin signo" }
extension FocusedValues { @Entry fileprivate var note: String? }

/// What the commands, scenes and tabs of an app have of their own: state and environment.
@MainActor @Suite(.serialized) struct StateOfCustomContentTests {
    @Observable final class Model { var name = "uno" }

    private struct CountCommands: Commands {
        let model: Model
        @State private var count = 0
        @Environment(\.sign) private var sign
        @FocusedValue(\.note) private var note
        var body: some Commands {
            CommandMenu("\(model.name) \(count) \(sign) \(note ?? "-")") {
                Button("Más") { count += 1 }
            }
        }
    }

    private struct Pair: Commands {
        let model: Model
        var body: some Commands {
            CountCommands(model: model)
            CountCommands(model: model)
        }
    }

    private struct Notes: Scene {
        let model: Model
        @State private var title = "Notas"
        var body: some Scene {
            Window(title, id: "notes") { Button("Cambiar") { title = "Otras" } }.commands { Pair(model: model) }
        }
    }

    private struct Sample: App {
        let model: Model
        init() { model = Model() }
        init(model: Model) { self.model = model }
        var body: some Scene { Notes(model: model) }
    }

    @MainActor private final class Taken {
        var entries: [_SceneEntry] = []
        var menus: [_CommandList.Menu] {
            var list = _CommandList()
            entries.forEach { $0.commands.forEach { $0(&list) } }
            return list.menus
        }
    }

    @Test func customCommandsKeepTheirStateAndFollowWhatTheyRead() throws {
        let taken = Taken(), model = Model()
        let hosting = NSHostingView(rootView: _AppContent(app: Sample(model: model)) { entries, _ in taken.entries = entries }
            .environment(\.sign, "+"))
        hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        hosting.layout()
        #expect(taken.menus.map(\.name) == ["uno 0 + -", "uno 0 + -"])
        // Each of the two has its own count.
        let menu = Screen(try #require(taken.menus.last).content, width: 200, height: 100)
        try menu.click("Más")
        try menu.click("Más")
        hosting.layout()
        #expect(taken.menus.map(\.name) == ["uno 0 + -", "uno 2 + -"])
        model.name = "dos"
        hosting.layout()
        #expect(taken.menus.map(\.name) == ["dos 0 + -", "dos 2 + -"])
    }

    private struct CountTab: TabContent {
        @State private var count = 0
        var body: some TabContent<Int> {
            Tab("Pestaña \(count)", systemImage: "star", value: 1) { Button("Sumar") { count += 1 } }
        }
    }

    @Test func customTabsKeepTheirState() throws {
        let screen = Screen(TabView(selection: .constant(1)) { CountTab() }, width: 300, height: 200)
        try screen.click("Sumar")
        try screen.click("Sumar")
        #expect(screen.strings.contains("Pestaña 2"))
    }
}
#endif
