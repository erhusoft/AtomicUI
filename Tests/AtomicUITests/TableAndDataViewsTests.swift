import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Table and Data Views Tests")
@MainActor
struct TableAndDataViewsTests {

    struct Person: Identifiable, Hashable {
        let id: Int
        let name: String
        let score: Int
    }

    // 1. TableColumn and TableColumnContent
    @Test("TableColumn creation and properties")
    func tableColumnBasics() {
        let column = TableColumn("Name") { (person: Person) in
            Text(person.name)
        }
        #expect(column.title == Text("Name"))

        let leadingAlignment = TableColumnAlignment.leading
        let trailingAlignment = TableColumnAlignment.trailing
        #expect(leadingAlignment != trailingAlignment)
    }

    // 2. TableRow and TableRowContent
    @Test("TableRow creation")
    func tableRowBasics() {
        let person = Person(id: 1, name: "Alice", score: 95)
        let row = TableRow(person)
        #expect(row.value.id == 1)
        #expect(row.value.name == "Alice")

        let emptyRows = EmptyTableRowContent<Person>()
        #expect(type(of: emptyRows) == EmptyTableRowContent<Person>.self)
    }

    // 3. Table view construction
    @Test("Table initialization with rows and columns")
    func tableBasics() {
        let people = [
            Person(id: 1, name: "Alice", score: 95),
            Person(id: 2, name: "Bob", score: 88)
        ]

        let table = Table(people) {
            TableColumn("Name") { (p: Person) in Text(p.name) }
            TableColumn("Score") { (p: Person) in Text("\(p.score)") }
        }

        // It takes the room it is given, and asks for none.
        #expect(NSHostingController(rootView: table).sizeThatFits(in: CGSize(width: 300, height: 200)) == CGSize(width: 300, height: 200))
        #expect(NSHostingView(rootView: table).fittingSize == .zero)
    }

    // 4. TableStyle implementations
    @Test("TableStyle implementations and configurations")
    func tableStyleBasics() {
        let bordered = BorderedTableStyle()
        let inset = InsetTableStyle()
        let automatic = AutomaticTableStyle()
        let config = TableStyleConfiguration()

        #expect(type(of: bordered.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: inset.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: automatic) == AutomaticTableStyle.self)
    }

    // 5. View tableStyle modifier
    @Test("View tableStyle modifier")
    func viewTableStyleModifier() {
        let people = [Person(id: 1, name: "Alice", score: 95)]
        let table = Table(people) {
            TableColumn("Name") { (p: Person) in Text(p.name) }
        }.tableStyle(.bordered)

        #expect(table != nil)
    }
}
