import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("TableRowContent and Scrollable Providers Tests")
struct TableRowContentAndScrollableTests {

    struct Person: Identifiable {
        let id: Int
        let name: String
    }

    struct MyDynamicRows: DynamicTableRowContent {
        typealias TableRowValue = Person
        typealias TableRowBody = EmptyTableRowContent<Person>

        var tableRowBody: EmptyTableRowContent<Person> {
            EmptyTableRowContent<Person>()
        }
    }

    struct MyRowModifier: _TableRowContentModifier {
        func body(content: TableRow<Person>) -> TableRow<Person> {
            content
        }
    }

    @Test("DynamicTableRowContent and _TableRowContentModifier")
    func tableRowContentBasics() {
        let dynamicRows = MyDynamicRows()
        #expect(type(of: dynamicRows.tableRowBody) == EmptyTableRowContent<Person>.self)

        let row = TableRow(Person(id: 1, name: "Alice"))
        let modifier = MyRowModifier()
        let modified = modifier.body(content: row)
        #expect(modified.value.name == "Alice")
    }

    struct MyScrollableContentProvider: _ScrollableContentProvider {
        var contentOffset: CGPoint { .zero }
    }

    struct MyScrollViewGestureProvider: _ScrollViewGestureProvider {
        var allowsSimultaneousScrolling: Bool { true }
    }

    struct MyScrollableLayout: _ScrollableLayout {
        func layout(item: _ScrollableLayoutItem, proxy: _ScrollableLayoutProxy) {}
    }

    @Test("_Scrollable protocols and layout types")
    func scrollableLayoutBasics() {
        let contentProvider = MyScrollableContentProvider()
        #expect(contentProvider.contentOffset == .zero)

        let gestureProvider = MyScrollViewGestureProvider()
        #expect(gestureProvider.allowsSimultaneousScrolling)

        let proxy = _ScrollableLayoutProxy()
        let item = _ScrollableLayoutItem()
        let layout = MyScrollableLayout()
        layout.layout(item: item, proxy: proxy)

        let layoutView = _ScrollableLayoutView {
            Text("Scrollable Content")
        }
        #expect(type(of: layoutView.body) != nil)
    }
}
