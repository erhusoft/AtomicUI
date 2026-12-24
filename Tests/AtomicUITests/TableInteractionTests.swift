#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Person: Identifiable {
    let id: Int
    let name: String
    let city: String
    let age: Int
}

private let people = [
    Person(id: 1, name: "Ana", city: "Lima", age: 31),
    Person(id: 2, name: "Bruno", city: "Quito", age: 45),
    Person(id: 3, name: "Carla", city: "Cusco", age: 27),
]

private final class Log: @unchecked Sendable {
    var single: Int?
    var many: Set<Int> = []
}

private struct Plain: View {
    var body: some View {
        Table(people) {
            TableColumn("Name", value: \.name)
            TableColumn("City") { (person: Person) in Text(person.city) }
            TableColumn("Age") { (person: Person) in Text("\(person.age)") }
        }
    }
}

private struct Fixed: View {
    var body: some View {
        Table(people) {
            TableColumn("Name", value: \.name).width(90)
            TableColumn("City", value: \.city)
        }
    }
}

private struct Selecting: View {
    let log: Log
    @State private var one: Int?
    @State private var several: Set<Int> = []
    let multiple: Bool

    var body: some View {
        if multiple {
            Table(people, selection: Binding(get: { several }, set: { several = $0; log.many = $0 })) {
                TableColumn("Name", value: \.name)
            }
        } else {
            Table(people, selection: Binding(get: { one }, set: { one = $0; log.single = $0 })) {
                TableColumn("Name", value: \.name)
            }
        }
    }
}

@MainActor @Suite(.serialized) struct TableInteractionTests {
    private func places<V: View>(_ screen: Screen<V>) -> [String: CGPoint] {
        Dictionary(screen.texts.map { ($0.string, CGPoint(x: $0.x, y: $0.y)) }, uniquingKeysWith: { a, _ in a })
    }

    @Test func itShowsAHeaderAndARowForEachValue() throws {
        let at = places(Screen(Plain(), width: 360, height: 240))
        let name = try #require(at["Name"]), city = try #require(at["City"]), age = try #require(at["Age"])
        #expect(name.y == city.y && city.y == age.y && name.x < city.x && city.x < age.x)
        for person in people {
            let first = try #require(at[person.name]), second = try #require(at[person.city])
            let third = try #require(at["\(person.age)"])
            #expect(first.y > name.y && first.y == second.y && second.y == third.y)
            // The titles go two points further than the cells, as on the Mac.
            #expect(first.x == name.x - 2 && second.x == city.x - 2 && third.x == age.x - 2)
        }
        #expect(try #require(at["Bruno"]).y > (try #require(at["Ana"]).y))
        #expect(!at.keys.contains { $0.hasPrefix("Table with") })
    }

    @Test func aColumnKeepsTheWidthItIsGiven() throws {
        let at = places(Screen(Fixed(), width: 360, height: 240))
        // Between two columns there are 17 points, as on the Mac.
        #expect(try #require(at["City"]).x - (try #require(at["Name"]).x) == 90 + 17)
    }

    @Test func aCellHasOneLineUnlessItSaysOther() throws {
        struct Long: View {
            var lines: Int??
            var body: some View {
                Table([Person(id: 1, name: "Una comida de nombre muy largo", city: "Lima", age: 1)]) {
                    TableColumn("Name") { person in
                        if let lines { Text(person.name).lineLimit(lines) } else { Text(person.name) }
                    }.width(90)
                    TableColumn("City", value: \.city).width(90)
                }.lineLimit(3)
            }
        }
        func rowHeight(_ view: Long) throws -> Double {
            let at = places(Screen(view, width: 360, height: 240))
            return 2 * (Double(try #require(at["Lima"]).y) - Double(try #require(at["City"]).y))
        }
        let one = try rowHeight(Long())
        #expect(try rowHeight(Long(lines: .some(1))) == one)
        #expect(try rowHeight(Long(lines: .some(nil))) > one)
    }

    @Test func aClickSelectsTheRow() throws {
        let log = Log()
        let screen = Screen(Selecting(log: log, multiple: false), width: 360, height: 240)
        try screen.click("Bruno")
        #expect(log.single == 2)
        try screen.click("Carla")
        #expect(log.single == 3)
    }

    @Test func aClickChoosesOneRowOfSeveral() throws {
        let log = Log()
        let screen = Screen(Selecting(log: log, multiple: true), width: 360, height: 240)
        try screen.click("Ana")
        #expect(log.many == [1])
        try screen.click("Carla")
        #expect(log.many == [3])
    }
}
#endif
