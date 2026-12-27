#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private struct Vertical: View {
    let columns: [GridItem]
    var alignment = HorizontalAlignment.center
    var count = 5

    var body: some View {
        LazyVGrid(columns: columns, alignment: alignment) {
            ForEach(0..<count) { Text("c\($0)") }
        }
    }
}

private struct Mixed: View {
    let log: Log
    @State private var count = 2

    var body: some View {
        ScrollView {
            LazyVGrid(columns: [GridItem(.fixed(60)), GridItem(.fixed(60))]) {
                Button("more") { count += 1 }
                ForEach(0..<count) { index in
                    Button("b\(index)") { log.events.append("b\(index)") }
                }
                if count > 2 { Text("last") }
            }
        }
    }
}

private struct Horizontal: View {
    var body: some View {
        ScrollView(.horizontal) {
            LazyHGrid(rows: [GridItem(.fixed(30)), GridItem(.fixed(30))], spacing: 20) {
                ForEach(0..<5) { Text("c\($0)") }
            }
        }
    }
}

@MainActor @Suite(.serialized) struct LazyGridTests {
    private func places<V: View>(_ screen: Screen<V>) -> [String: CGPoint] {
        Dictionary(screen.texts.map { ($0.string, CGPoint(x: $0.x, y: $0.y)) }, uniquingKeysWith: { a, _ in a })
    }

    private func grid(_ columns: [GridItem], alignment: HorizontalAlignment = .center) -> [String: CGPoint] {
        places(Screen(Vertical(columns: columns, alignment: alignment), width: 200, height: 200))
    }

    @Test func cellsFillEachRowInOrder() throws {
        let item = GridItem(.fixed(50), alignment: .leading)
        let at = grid([item, item, item])
        let first = try #require(at["c0"]), second = try #require(at["c1"])
        let third = try #require(at["c2"]), fourth = try #require(at["c3"])
        #expect(second.y == first.y && third.y == first.y)
        // Three columns of 50 and two gaps of 8, centred in 200.
        #expect(first.x == 17 && second.x == 75 && third.x == 133)
        #expect(fourth.x == first.x && fourth.y > first.y + 8)
    }

    @Test func theGridAlignmentPlacesTheColumns() throws {
        let item = GridItem(.fixed(50), alignment: .leading)
        #expect(try #require(grid([item, item], alignment: .leading)["c0"]).x == 0)
        #expect(try #require(grid([item, item], alignment: .trailing)["c0"]).x == 92)
    }

    @Test func flexibleColumnsShareTheWidth() throws {
        let item = GridItem(.flexible(), alignment: .leading)
        let at = grid([item, item])
        #expect(try #require(at["c0"]).x == 0)
        #expect(try #require(at["c1"]).x == 104)
    }

    @Test func aFlexibleColumnTakesWhatFixedOnesLeave() throws {
        let at = grid([GridItem(.fixed(40), spacing: 20, alignment: .leading),
                       GridItem(.flexible(), alignment: .leading)])
        #expect(try #require(at["c0"]).x == 0)
        #expect(try #require(at["c1"]).x == 60)
        #expect(try #require(at["c2"]).x == 0)
    }

    @Test func anAdaptiveItemMakesAsManyColumnsAsFit() throws {
        let at = grid([GridItem(.adaptive(minimum: 40), alignment: .leading)])
        // Four columns of 44 in 200.
        #expect(["c0", "c1", "c2", "c3", "c4"].compactMap { at[$0]?.x } == [0, 52, 104, 156, 0])
        #expect(try #require(at["c4"]).y > (try #require(at["c0"]).y))
    }

    @Test func viewsFromEveryPartFlowTogetherAndChange() throws {
        let log = Log()
        let screen = Screen(Mixed(log: log), width: 200, height: 200)
        var at = places(screen)
        #expect(try #require(at["more"]).y == (try #require(at["b0"]).y))
        #expect(try #require(at["b1"]).y > (try #require(at["b0"]).y))
        try screen.click("b1")
        #expect(log.events == ["b1"])
        try screen.click("more")
        screen.settle()
        at = places(screen)
        #expect(try #require(at["b2"]).y == (try #require(at["b1"]).y))
        #expect(try #require(at["last"]).y > (try #require(at["b2"]).y))
    }

    /// Measured in SwiftUI: a cell without an alignment of its own takes the one of the grid.
    @Test func cellsTakeTheAlignmentOfTheGrid() throws {
        let item = GridItem(.fixed(60))
        let own = GridItem(.fixed(60), alignment: .leading)
        func offset(_ alignment: HorizontalAlignment) throws -> Double {
            try #require(grid([item, item], alignment: alignment)["c0"]).x
                - (try #require(grid([own, own], alignment: alignment)["c0"]).x)
        }
        let width = Double(Screen(Text("c0"), width: 200, height: 40).hosting.presentedItems.first { $0.content != nil }?.size.width ?? 0)
        #expect(width > 0)
        #expect(try offset(.leading) == 0)
        #expect(try abs(offset(.center) - (60 - width) / 2) < 0.01)
        #expect(try abs(offset(.trailing) - (60 - width)) < 0.01)
    }

    /// Measured in SwiftUI: a lazy stack is as wide as it is offered, and aligns its children in that width.
    @Test func aLazyStackTakesTheWholeBreadth() throws {
        func x(_ alignment: HorizontalAlignment) throws -> (first: Double, wide: Double) {
            let screen = Screen(LazyVStack(alignment: alignment) {
                Text("a")
                Color.red.frame(width: 50, height: 10)
            }.background(Color.blue), width: 200, height: 200)
            return (try #require(screen.texts.first { $0.string == "a" }).x,
                    try #require(screen.hosting.presentedItems.first { $0.size.width == 50 }).frame.x)
        }
        #expect(try x(.leading).first == 0)
        #expect(try x(.leading).wide == 0)
        #expect(try x(.center).wide == 75)
        #expect(try x(.trailing).wide == 150)

        let row = Screen(LazyHStack(alignment: .bottom) { Color.red.frame(width: 20, height: 50) }, width: 200, height: 200)
        #expect(try #require(row.hosting.presentedItems.first { $0.size.height == 50 }).frame.y == 150)
    }

    @Test func aHorizontalGridFillsEachColumn() throws {
        let at = places(Screen(Horizontal(), width: 200, height: 200))
        let first = try #require(at["c0"]), second = try #require(at["c1"])
        let third = try #require(at["c2"])
        #expect(second.y == first.y + 38)
        #expect(third.y == first.y && third.x > first.x + 20)
    }

    /// Measured in SwiftUI: AtomicUI/Probes, `lazy-grids`.
    @Test func aModifierAroundSeveralCellsGoesToEach() throws {
        let item = GridItem(.fixed(60), alignment: .leading)
        let at = places(Screen(LazyVGrid(columns: [item, item]) { ForEach(0..<3) { Text("c\($0)") }.padding(4) }, width: 200, height: 200))
        #expect(try #require(at["c1"]).y == (try #require(at["c0"]).y))
        #expect(try #require(at["c1"]).x == (try #require(at["c0"]).x) + 68)
        #expect(try #require(at["c2"]).x == (try #require(at["c0"]).x))
    }

    @Test func aSectionBeginsALineAndItsHeaderTakesAllOfIt() throws {
        let item = GridItem(.fixed(60), alignment: .leading)
        let at = places(Screen(LazyVGrid(columns: [item, item], alignment: .leading) {
            Text("before")
            Section { ForEach(0..<3) { Text("c\($0)") } } header: { Text("header") } footer: { Text("footer") }
        }, width: 200, height: 300))
        let y = try ["before", "header", "c0", "c2", "footer"].map { try #require(at[$0]).y }
        #expect(y == y.sorted() && Set(y).count == 5)
        #expect(at["header"]?.x == 0 && at["footer"]?.x == 0)
        #expect(at["c1"]?.y == at["c0"]?.y)
    }

    /// Each view of a header has a line of its own, with the spacing of the grid between them, as in SwiftUI of macOS
    /// 15.8.3 [O: AtomicUI/Probes, `lazy-grids`].
    @Test func eachViewOfAHeaderHasALineOfItsOwn() throws {
        let item = GridItem(.fixed(60))
        let at = places(Screen(LazyVGrid(columns: [item, item], spacing: 8) {
            Section { ForEach(0..<2) { Text("c\($0)") } } header: { Text("h").frame(height: 10); Text("i").frame(height: 10) }
        }, width: 200, height: 300))
        let h = try #require(at["h"]), i = try #require(at["i"])
        #expect(abs(i.y - h.y - 18) < 0.01)
    }

    private struct Sections: View {
        let pinned: PinnedScrollableViews
        let isGrid: Bool
        let position: Double
        var body: some View {
            ScrollView {
                if isGrid { LazyVGrid(columns: [GridItem(.fixed(60))], spacing: 0, pinnedViews: pinned) { sections } }
                else { LazyVStack(spacing: 0, pinnedViews: pinned) { sections } }
            }
            .scrollPosition(.constant(ScrollPosition(y: position)))
        }
        var sections: some View {
            ForEach(0..<3) { s in
                Section { ForEach(0..<4) { Text("\(s).\($0)").frame(height: 40) } } header: { Text("h\(s)").frame(height: 20) } footer: { Text("f\(s)").frame(height: 20) }
            }
        }
    }

    @Test(arguments: [true, false]) func pinnedViewsStayWhileTheirSectionGoesBy(isGrid: Bool) throws {
        func at(_ position: Double, _ pinned: PinnedScrollableViews) throws -> [String: CGPoint] {
            let screen = Screen(Sections(pinned: pinned, isGrid: isGrid, position: position), width: 100, height: 100)
            screen.settle()
            return places(screen)
        }
        let top = try #require(try at(0, .sectionHeaders)["h0"]).y
        #expect(try at(50, .sectionHeaders)["h0"]?.y == top)
        // Its content ends 10 points from the top: it goes with it.
        #expect(try at(170, .sectionHeaders)["h0"]?.y == top - 10)
        #expect(try at(230, .sectionHeaders)["h1"]?.y == top)
        #expect(try at(0, .sectionFooters)["f0"]?.y == top + 80)
        #expect(try at(50, [])["h0"]?.y != top)
    }

    /// Measured in SwiftUI: inside a scroll view too, where only some of the rows are made.
    @Test(arguments: [true, false]) func aModifierAroundLazyRowsGoesToEach(isGrid: Bool) throws {
        let rows = ForEach(0..<40) { Text("r\($0)").frame(height: 20) }.padding(.vertical, 3)
        let screen = Screen(ScrollView {
            if isGrid { LazyVGrid(columns: [GridItem(.fixed(60))], spacing: 2) { rows } } else { LazyVStack(spacing: 2) { rows } }
        }.scrollPosition(.constant(ScrollPosition(y: 280))), width: 100, height: 100)
        screen.settle()
        let at = places(screen)
        // Each one takes 26 points and there are 2 between them.
        #expect(try #require(at["r11"]).y - (try #require(at["r10"]).y) == 28)
        #expect(at["r0"] == nil)
    }
}
#endif
