#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@MainActor @Suite(.serialized) struct CollectionRowInteractionTests {
    private struct Entry: Identifiable {
        let id: Int
        var name: String { "Row \(id)" }
    }

    private final class Visits {
        var built: Set<Int> = []
        func label(_ entry: Entry) -> Text {
            built.insert(entry.id)
            return Text(entry.name)
        }
    }

    @Test func listBuildsOnlyNearbyRowsAndScrollToFindsAnUnmountedRow() throws {
        let rows = (0..<2_000).map(Entry.init)
        let visits = Visits()
        let screen = Screen(ScrollViewReader { proxy in
            VStack {
                Button("Jump") { proxy.scrollTo(1_500, anchor: .top) }
                List(rows) { visits.label($0) }.frame(height: 120)
            }
        }, width: 250, height: 170)
        #expect(screen.strings.contains("Row 0"))
        #expect(visits.built.count < 30)
        #expect(!visits.built.contains(1_500))

        try screen.click("Jump")
        screen.settle()
        #expect(screen.strings.contains("Row 1500"))
        #expect(!screen.strings.contains("Row 0"))
        #expect(visits.built.count < 65)
    }

    @Test func tableBuildsOnlyNearbyCellsAndRevealsAProgrammaticTarget() throws {
        let rows = (0..<2_000).map(Entry.init)
        let visits = Visits()
        let screen = Screen(ScrollViewReader { proxy in
            VStack {
                Button("Jump") { proxy.scrollTo(999, anchor: .center) }
                Table(rows) {
                    TableColumn("Name") { (entry: Entry) in visits.label(entry) }
                }
                .frame(height: 150)
            }
        }, width: 250, height: 190)
        #expect(screen.strings.contains("Row 0"))
        #expect(visits.built.count < 30)
        try screen.click("Jump")
        screen.settle()
        #expect(screen.strings.contains("Row 999"))
        #expect(!screen.strings.contains("Row 0"))
        #expect(visits.built.count < 65)
    }

    @Test func scrollToKeepsItsTargetVisibleAfterVariableRowsAreMeasured() throws {
        let screen = Screen(ScrollViewReader { proxy in
            VStack {
                Button("Jump") { proxy.scrollTo(700, anchor: .top) }
                List(0..<1_000, id: \.self) { index in
                    Text("Item \(index)").frame(height: index.isMultiple(of: 3) ? 90 : 20)
                }
                .frame(height: 110)
            }
        }, width: 240, height: 150)
        try screen.click("Jump")
        #expect(screen.strings.contains("Item 700"))
    }

    private struct MovingList: View {
        @State private var rows = [1, 2, 3, 4].map(Entry.init)

        var body: some View {
            VStack {
                Text("Order: " + rows.map { String($0.id) }.joined(separator: ","))
                List {
                    ForEach(rows) { Text($0.name) }
                        .onMove { source, destination in
                            guard let index = source.first else { return }
                            let item = rows.remove(at: index)
                            rows.insert(item, at: destination - (index < destination ? 1 : 0))
                        }
                }
            }
        }
    }

    @Test func aRowIsMovedByAnyPlaceOfItAndAnOutsideReleaseCancels() throws {
        let screen = Screen(MovingList(), width: 260, height: 220)
        let host = try #require(screen.hosting.graphHost)

        func middle(of row: Int) throws -> Double {
            let text = try #require(screen.hosting.presentedItems.first { item in
                guard case let .text(string, _, _, _, _, _, _, _, _)? = item.content else { return false }
                return string == "Row \(row)"
            })
            return text.frame.y + text.size.height / 2
        }
        func drag(_ row: Int, to end: LayoutPoint, time: Double) throws {
            let start = LayoutPoint(x: 200, y: try middle(of: row))
            host.send(.down(start, time: time))
            host.send(.move(LayoutPoint(x: start.x, y: start.y + 5), time: time + 0.05))
            host.send(.move(end, time: time + 0.1))
            screen.settle()
            host.send(.up(end, time: time + 0.2))
            screen.settle()
        }

        try drag(1, to: LayoutPoint(x: 100, y: middle(of: 3) + 6), time: 0)
        #expect(screen.strings.contains("Order: 2,3,1,4"))
        try drag(4, to: LayoutPoint(x: 100, y: middle(of: 2) - 6), time: 1)
        #expect(screen.strings.contains("Order: 4,2,3,1"))
        // The room below the rows is their end.
        try drag(4, to: LayoutPoint(x: 100, y: 210), time: 2)
        #expect(screen.strings.contains("Order: 2,3,1,4"))
        try drag(2, to: LayoutPoint(x: -15, y: 5), time: 3)
        #expect(screen.strings.contains("Order: 2,3,1,4"))
    }

    private struct Record: Identifiable {
        let id: Int
        let name: String
        let score: Int
    }

    @Test func sortableHeadersToggleAndSelectionSurvivesTheReorder() throws {
        let records = [
            Record(id: 1, name: "Grace", score: 10),
            Record(id: 2, name: "Ada", score: 2),
            Record(id: 3, name: "Alan", score: 2),
        ]
        var selected: Int? = 1
        let selection = Binding(get: { selected }, set: { selected = $0 })
        let screen = Screen(Table(records, selection: selection) {
            TableColumn("Name", value: \.name)
            TableColumn("Score") { (row: Record) in Text("\(row.score) pt") }.sortBy(\.score)
            TableColumn("Note") { (_: Record) in Text("—") }
        }, width: 380, height: 190)
        func names() -> [String] { screen.strings.filter { ["Ada", "Alan", "Grace"].contains($0) } }
        #expect(names() == ["Grace", "Ada", "Alan"])
        try screen.click("Name")
        #expect(names() == ["Ada", "Alan", "Grace"])
        try screen.click("Name")
        #expect(names() == ["Grace", "Alan", "Ada"])
        try screen.click("Score")
        #expect(names() == ["Ada", "Alan", "Grace"])
        try screen.click("Score")
        #expect(names() == ["Grace", "Ada", "Alan"])
        try screen.click("Note")
        #expect(names() == ["Grace", "Ada", "Alan"])
        #expect(selected == 1)
    }
}
#endif
