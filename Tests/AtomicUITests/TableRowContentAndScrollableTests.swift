#if canImport(AppKit)
import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("TableRowContent and Scrollable Providers Tests")
@MainActor
struct TableRowContentAndScrollableTests {

    struct Person: Identifiable {
        let id: Int
        let name: String
    }

    struct MyDynamicRows: DynamicTableRowContent {
        typealias TableRowValue = Person
        typealias TableRowBody = EmptyTableRowContent<Person>
        let data: [Person] = []

        var tableRowBody: EmptyTableRowContent<Person> {
            EmptyTableRowContent<Person>()
        }
    }

    struct MyRowModifier: _TableRowContentModifier {
        func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) { row.isSelectionDisabled = true }
    }

    @Test("DynamicTableRowContent and _TableRowContentModifier")
    func tableRowContentBasics() {
        let dynamicRows = MyDynamicRows()
        #expect(type(of: dynamicRows.tableRowBody) == EmptyTableRowContent<Person>.self)

        let row = TableRow(Person(id: 1, name: "Alice"))
        let modifier = MyRowModifier()
        let modified = ModifiedContent(content: row, modifier: modifier)._tableRows()
        #expect(modified.first?.value?.name == "Alice")
        #expect(modified.first?.isSelectable == false)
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
        _ = type(of: layoutView.body)
    }
}
#endif
