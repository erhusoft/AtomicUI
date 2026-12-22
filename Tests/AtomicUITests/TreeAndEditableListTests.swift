#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Node: Identifiable, Hashable {
    let id: Int
    var name: String
    var children: [Node]?
}

/// Lists of trees and of collections that can be edited, and what is shared from a button.
@MainActor @Suite(.serialized) struct TreeAndEditableListTests {
    private static let tree = [
        Node(id: 1, name: "Folder", children: [
            Node(id: 2, name: "File"), Node(id: 3, name: "Inner", children: [Node(id: 4, name: "Deep")]),
        ]),
        Node(id: 5, name: "Loose"),
    ]

    /// The regions with the arrows of the rows, from the top.
    private func arrows<V: View>(_ screen: Screen<V>) -> [DisplayListItem] {
        screen.hosting.presentedItems.filter {
            if case let .hitRegion(region)? = $0.content { region.kind == .press && $0.size == LayoutSize(width: 13, height: 16) } else { false }
        }.sorted { $0.frame.y < $1.frame.y }
    }

    private func press<V: View>(_ item: DisplayListItem?, in screen: Screen<V>) throws {
        let item = try #require(item)
        screen.click(x: item.frame.x + 8, y: item.frame.y + 8)
        screen.settle()
    }

    @Test func aTreeOpensInTheRowsOfItsList() throws {
        let screen = Screen(List(Self.tree, children: \.children) { Text($0.name) }, width: 240, height: 300)
        screen.settle()
        #expect(screen.strings == ["Folder", "Loose"])
        try press(arrows(screen).first, in: screen)
        #expect(screen.strings == ["Folder", "File", "Inner", "Loose"])
        try press(arrows(screen).last, in: screen)
        #expect(screen.strings == ["Folder", "File", "Inner", "Deep", "Loose"])
        // What is inside another element sits further in.
        let x = Dictionary(uniqueKeysWithValues: screen.texts.map { ($0.string, $0.x) })
        #expect(try #require(x["Deep"]) > #require(x["Inner"]) && #require(x["Inner"]) > #require(x["Folder"]))
        try press(arrows(screen).first, in: screen)
        #expect(screen.strings == ["Folder", "Loose"])
    }

    @Test func theRowsOfATreeAreChosen() throws {
        var chosen: Int?
        let screen = Screen(
            List(Self.tree, children: \.children, selection: Binding(get: { chosen }, set: { chosen = $0 })) { Text($0.name) },
            width: 240, height: 300)
        try screen.click("Loose")
        #expect(chosen == 5)
    }

    @Test func aTreeOfBindingsChangesItsData() throws {
        var tree = Self.tree
        let group = OutlineGroup(Binding(get: { tree }, set: { tree = $0 }), children: \.children) { node in
            Button(node.wrappedValue.name) { node.wrappedValue.name += "!" }
        }
        let inner = try #require(group.nodes[0].children?()[1].children?().first)
        try Screen(AnyView(inner.view())).click("Deep")
        #expect(tree[0].children?[1].children?[0].name == "Deep!")
    }

    @Test func editActionsMoveAndDelete() {
        var numbers = [1, 2, 3, 4]
        let binding = Binding(get: { numbers }, set: { numbers = $0 })
        let all = ForEach(binding, id: \.self, editActions: .all) { Text(verbatim: "\($0.wrappedValue)") }
        all._moveRows?(IndexSet(integer: 0), 3)
        #expect(numbers == [2, 3, 1, 4])
        all._deleteRows?(IndexSet([0, 3]))
        #expect(numbers == [3, 1])
        let moves = ForEach(binding, id: \.self, editActions: .move) { Text(verbatim: "\($0.wrappedValue)") }
        #expect(moves._moveRows != nil && moves._deleteRows == nil)
    }

    @Test func aRowIsDeletedBySwipingIt() throws {
        var deleted: IndexSet?
        let screen = Screen(List {
            ForEach(["a", "b", "c"], id: \.self) { Text($0) }.onDelete { deleted = $0 }
        }, width: 240, height: 200)
        screen.settle()
        let row = try #require(screen.texts.first { $0.string == "b" })
        screen.scroll(x: -80, at: (row.x + 4, row.y + 4))
        screen.settle()
        try screen.click("Delete")
        #expect(deleted == IndexSet(integer: 1))
    }

    @Test func aShareButtonHandsOverItsItems() throws {
        var shared: _SharedContent?
        _Sharing.presenter = { shared = $0 }
        defer { _Sharing.presenter = nil }
        let url = try #require(URL(string: "https://example.com"))
        let screen = Screen(ShareLink("Send", items: [url, url], subject: Text("Subject"), message: Text("Look")))
        try screen.click("Send")
        #expect(shared?.items.count == 2 && shared?.subject == "Subject" && shared?.message == "Look")
        #expect(shared?.items.first?.item as? URL == url)
    }
}
#endif
