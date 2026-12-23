#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// The places and the colors were measured in lists of SwiftUI on the Mac.
@MainActor @Suite(.serialized) struct ListLabelAndLinkTests {
    private func item<V: View>(_ name: String, in screen: Screen<V>) throws -> DisplayListItem {
        try #require(screen.hosting.presentedItems.first {
            switch $0.content {
            case .text(let string, _, _, _, _, _, _, _, _)?: string == name
            case .symbol(let symbol, _, _, _, _, _, _)?: symbol == name
            default: false
            }
        })
    }

    private func color(_ item: DisplayListItem) -> (red: Double, green: Double, blue: Double, alpha: Double)? {
        switch item.content {
        case .text(_, _, _, _, _, let red, let green, let blue, let alpha)?: (red, green, blue, alpha)
        case .symbol(_, _, let red, let green, let blue, let alpha, _)?: (red, green, blue, alpha)
        default: nil
        }
    }

    @Test(arguments: [(ListKind.inset, 38.0), (.sidebar, 40), (.plain, 30), (.smallSidebar, 36), (.largeSidebar, 44)])
    func theIconsOfAListHaveAColumn(kind: ListKind, title: Double) throws {
        let screen = Screen(kind.list { Label("Uno", systemImage: "star"); Label("Dos", systemImage: "person.3") },
                            width: 300, height: 160)
        for text in ["Uno", "Dos"] {
            let place = try item(text, in: screen)
            #expect(abs(place.frame.x - title) < 0.51, "\(kind)")
        }
    }

    @Test func aLabelOutsideAListAndOneWithItsOwnStyleKeepTheirSpace() throws {
        let screen = Screen(List { Label("Uno", systemImage: "star").labelStyle(.titleAndIcon) }, width: 300, height: 160)
        #expect(try abs(item("Uno", in: screen).frame.x - 41) < 0.51)
        let ink = try #require(color(item("star", in: screen)))
        #expect(ink.blue < 0.01, "only the style of the list gives its icons the accent")
    }

    @Test func theIconsOfAListTakeTheirColorFromTheRowAndNotFromTheTint() throws {
        let screen = Screen(List {
            Label("Uno", systemImage: "star")
            Label("Dos", systemImage: "heart").listItemTint(.green)
            Label("Tres", systemImage: "bolt").foregroundStyle(.red)
        }.tint(.red), width: 300, height: 160)
        let accent = try #require(color(item("star", in: screen)))
        let green = try #require(color(item("heart", in: screen)))
        let own = try #require(color(item("bolt", in: screen)))
        #expect(accent.blue > 0.9 && accent.red < 0.3)
        #expect(green.green > 0.7 && green.blue < 0.4)
        #expect(own.red > 0.9 && own.blue < 0.4)
        #expect(try color(item("Dos", in: screen))?.green == 0, "the title keeps its ink")
    }

    @Test func aSidebarUsesTheTintAndIsFainterInAWindowThatIsNotInUse() throws {
        func shown(_ state: ControlActiveState) -> Screen<some View> {
            Screen(List { Label("Uno", systemImage: "star"); Text("Dos").foregroundStyle(.secondary); Text("Tres").foregroundStyle(.red) }
                .listStyle(.sidebar).tint(.red).transformEnvironment(\.controlActiveState) { $0 = state }, width: 300, height: 160)
        }
        let active = shown(.key), inactive = shown(.inactive)
        let icons = try [active, inactive].map { try #require(color(item("star", in: $0))) }
        #expect(icons.allSatisfy { $0.red > 0.9 && $0.blue < 0.4 })
        #expect(icons[0].alpha == 1 && icons[1].alpha < 0.5)
        let titles = try [active, inactive].map { try #require(color(item("Uno", in: $0))?.alpha) }
        #expect(titles[0] > 0.8 && titles[1] < 0.35)
        for text in ["Dos", "Tres"] {
            #expect(try color(item(text, in: active))?.alpha == color(item(text, in: inactive))?.alpha, "it has a color of its own")
        }
    }

    @Test func theRowsHaveWholeHeightsAndASidebarKeepsItsTextsInALine() throws {
        let screen = Screen(List { Color.red.frame(width: 20, height: 20.3); Text("Dos"); Text("Tres") }, width: 300, height: 160)
        // The first row takes 29 points: 20.3 and 8 around it.
        #expect(try item("Dos", in: screen).frame.y == 43)
        #expect(try item("Tres", in: screen).frame.y == 67)
        let long = "Una frase bastante larga para la lista"
        #expect(Screen(List { Text(long) }, width: 160, height: 160).strings.count > 1
            || Screen(List { Text(long) }, width: 160, height: 160).hosting.presentedItems.contains { $0.size.height > 30 })
        let sidebar = Screen(List { Text(long); Text("Dos") }.listStyle(.sidebar), width: 160, height: 160)
        #expect(try item("Dos", in: sidebar).frame.y == 44)
    }

    @Test func theLineUnderALabelStartsAtItsTitle() throws {
        let screen = Screen(List { Label("Uno", systemImage: "star"); Text("Dos"); Text("Tres") }, width: 300, height: 160)
        let lines = screen.hosting.presentedItems.filter {
            if case .fillRect? = $0.content { $0.size.height == 1 } else { false }
        }.map { Double($0.frame.x) }
        #expect(lines == [38, 16])
    }

    // MARK: Links

    @Test func aLinkInAListIsAPlainRowThatAnswersFromSideToSide() throws {
        let screen = Screen(NavigationStack {
            List { NavigationLink("Uno") { Text("destino") }; Text("Dos") }
        }, width: 300, height: 160)
        #expect(!screen.hosting.presentedItems.contains { if case .control? = $0.content { true } else { false } })
        let row = try item("Uno", in: screen)
        #expect(row.frame.x == 16)
        screen.click(x: 250, y: row.frame.y + 6)
        screen.settle()
        #expect(screen.strings.contains("destino"))
    }

    @Test func aLinkThatLeadsNowhereIsDimmedAndDoesNotAnswer() throws {
        let alone = Screen(List { NavigationLink("Uno") { Text("destino") } }, width: 300, height: 160)
        #expect(alone.hosting.presentedItems.contains { if case .beginOpacity(0.5)? = $0.content { true } else { false } })
        let button = Screen(NavigationLink("Uno") { Text("destino") })
        #expect(!button.hosting.presentedItems.contains {
            if case let .hitRegion(region)? = $0.content { region.kind == .press } else { false }
        })
    }

    private struct Split: View {
        var body: some View {
            NavigationSplitView {
                List {
                    ForEach(1..<4) { number in NavigationLink("ver \(number)") { Text("destino \(number)") } }
                    NavigationLink("valor", value: 7)
                    NavigationLink("sin destino", value: "nada")
                }
                .navigationDestination(for: Int.self) { Text("valor es \($0)") }
            } detail: {
                Text("detalle")
            }
        }
    }

    @Test func theLinksOfASidebarShowInTheNextColumn() throws {
        let stage = Stage(Split(), width: 600, height: 300)
        defer { stage.close() }
        #expect(stage.strings.contains("detalle"))
        try stage.click("ver 1")
        stage.settle()
        #expect(stage.strings.contains("destino 1") && !stage.strings.contains("detalle") && stage.strings.contains("ver 1"))
        try stage.click("valor")
        stage.settle()
        #expect(stage.strings.contains("valor es 7") && !stage.strings.contains("destino 1"))
        try stage.click("sin destino")
        stage.settle()
        #expect(stage.strings.contains("valor es 7"), "a value without a destination changes nothing")
        // The keyboard goes through them as through any list.
        try stage.click("ver 1")
        try stage.press(.downArrow)
        stage.settle()
        #expect(stage.strings.contains("destino 2"))
    }

    @Test func eachColumnShowsItsLinksInTheNextOne() throws {
        let stage = Stage(NavigationSplitView {
            List { NavigationLink("a") { List { NavigationLink("b") { Text("hondo") } } } }
        } content: { Text("contenido") } detail: { Text("detalle") }, width: 700, height: 300)
        defer { stage.close() }
        try stage.click("a")
        stage.settle()
        #expect(stage.strings.contains("b") && !stage.strings.contains("contenido") && stage.strings.contains("detalle"))
        try stage.click("b")
        stage.settle()
        #expect(stage.strings.contains("hondo") && stage.strings.contains("b") && !stage.strings.contains("detalle"))
    }

    private struct Fruit: Identifiable, Hashable { let id: Int; let name: String }
    private struct Chosen: View {
        @State private var fruit: Fruit?
        var body: some View {
            NavigationSplitView {
                List([Fruit(id: 1, name: "pera"), Fruit(id: 2, name: "uva")], selection: $fruit) { NavigationLink($0.name, value: $0) }
            } detail: { Text("elegida \(fruit?.name ?? "ninguna")") }
        }
    }

    @Test func theValueOfALinkIsWhatTheListSelects() throws {
        let stage = Stage(Chosen(), width: 600, height: 300)
        defer { stage.close() }
        try stage.click("uva")
        stage.settle()
        #expect(stage.strings.contains("elegida uva"))
    }

    private struct LinkRow: View {
        let name: String
        var body: some View { NavigationLink { Text("en \(name)") } label: { HStack { Text(name); Spacer() } } }
    }

    @Test func aLinkInsideAViewOfTheAppIsARowToo() throws {
        let stage = Stage(NavigationSplitView {
            List(["uno", "dos"], id: \.self) { LinkRow(name: $0) }
        } detail: { Text("detalle") }, width: 600, height: 300)
        defer { stage.close() }
        try stage.click("dos")
        stage.settle()
        #expect(stage.strings.contains("en dos"))
    }
}

enum ListKind: Sendable {
    case inset, sidebar, plain, smallSidebar, largeSidebar

    @MainActor @ViewBuilder func list<V: View>(@ViewBuilder _ rows: () -> V) -> some View {
        let list = List(content: rows)
        switch self {
        case .inset: list
        case .plain: list.listStyle(.plain)
        case .sidebar: list.listStyle(.sidebar).environment(\.sidebarRowSize, .medium)
        case .smallSidebar: list.listStyle(.sidebar).environment(\.sidebarRowSize, .small)
        case .largeSidebar: list.listStyle(.sidebar).environment(\.sidebarRowSize, .large)
        }
    }
}
#endif
