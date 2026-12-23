#if os(macOS)
import AppKit
import Observation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@Observable private final class Model {
    var rows = Array(0..<1000)
}

private final class Built {
    var rows: Set<Int> = []
}

private struct Row: View {
    let index: Int
    let built: Built
    var height = 20.0
    @State private var presses = 0

    var body: some View {
        let _ = built.rows.insert(index)
        Button("row \(index)\(presses > 0 ? " pressed" : "")") { presses += 1 }.buttonStyle(.plain).frame(height: height)
    }
}

/// Of each height, so that the rows not made are not as long as they are taken to be.
private func varied(_ index: Int) -> Double { Double(20 + (index * 37) % 60) }

private struct Lists: View {
    enum Kind { case plain, varied, sections, grid, columns, group, eager }
    let model: Model
    let built: Built
    let kind: Kind

    @ViewBuilder private var list: some View {
        switch kind {
        case .plain:
            LazyVStack(spacing: 0) { ForEach(model.rows, id: \.self) { Row(index: $0, built: built) } }
        case .varied:
            LazyVStack(spacing: 0) {
                ForEach(model.rows, id: \.self) { Row(index: $0, built: built, height: varied($0)).id("id \($0)") }
            }
        case .sections:
            LazyVStack(spacing: 0) {
                ForEach(0..<20, id: \.self) { section in
                    Section("section \(section)") {
                        ForEach(section * 50..<(section + 1) * 50, id: \.self) { Row(index: $0, built: built) }
                    }
                }
            }
        case .grid:
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 0) {
                ForEach(model.rows, id: \.self) { Row(index: $0, built: built) }
            }
        case .columns:
            LazyHStack(spacing: 0) {
                ForEach(model.rows, id: \.self) { index in Row(index: index, built: built).frame(width: 80) }
            }
        case .group:
            LazyVStack(spacing: 0) { VStack(spacing: 0) { ForEach(model.rows, id: \.self) { Row(index: $0, built: built) } } }
        case .eager:
            VStack(spacing: 0) { ForEach(model.rows, id: \.self) { Row(index: $0, built: built) } }
        }
    }

    var body: some View {
        ScrollViewReader { proxy in
            VStack(spacing: 0) {
                Button("number") { proxy.scrollTo(500, anchor: .top) }
                Button("name") { proxy.scrollTo("id 500", anchor: .top) }
                Button("glide") { withAnimation(.linear(duration: 1)) { proxy.scrollTo("id 500", anchor: .top) } }
                ScrollView(kind == .columns ? .horizontal : .vertical) { list }.frame(height: 200)
            }
        }
    }
}

/// The rows of a lazy stack or grid are made as the scroll view needs them. What SwiftUI does was measured there.
@MainActor @Suite(.serialized) struct LazyRowsTests {
    private final class Clock { var now = 10.0 }

    private func screen(_ kind: Lists.Kind, _ model: Model = Model(), _ built: Built = Built(), clock: Clock = Clock())
        -> Screen<Lists> {
        let screen = Screen(Lists(model: model, built: built, kind: kind), width: 240, height: 300)
        screen.hosting.animationClock = { clock.now }
        screen.settle()
        return screen
    }

    private func y(_ row: Int, in screen: Screen<Lists>) -> Double? { screen.texts.first { $0.string == "row \(row)" }?.y }

    /// The top of the row, whose text is in its middle.
    private func top(_ row: Int, in screen: Screen<Lists>) -> Double? {
        screen.hosting.presentedItems.first {
            if case .text("row \(row)", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        }.map { $0.frame.y + $0.size.height / 2 - varied(row) / 2 }
    }

    private func areaTop(_ screen: Screen<Lists>) -> CGFloat {
        screen.hosting.presentedItems.first {
            if case .hitRegion(let region)? = $0.content { region.kind == .scroll } else { false }
        }?.frame.y ?? 0
    }

    @Test(arguments: [Lists.Kind.plain, .varied, .sections, .grid, .columns])
    private func onlyTheRowsNearbyAreMade(_ kind: Lists.Kind) {
        let built = Built()
        let screen = screen(kind, Model(), built)
        #expect(screen.strings.contains("row 0"))
        #expect(built.rows.count < 60, "\(built.rows.count)")
        screen.scroll(x: -1_000_000, y: -1_000_000)
        screen.settle()
        #expect(screen.strings.contains("row 999"))
        #expect(built.rows.contains(999) && !built.rows.contains(500) && built.rows.count < 160, "\(built.rows.count)")
    }

    @Test(arguments: [Lists.Kind.group, .eager]) private func aStackThatIsNotLazyMakesThemAll(_ kind: Lists.Kind) {
        let built = Built()
        _ = screen(kind, Model(), built)
        #expect(built.rows.count == 1000)
    }

    @Test func scrollToFindsARowThatIsNotMade() throws {
        for (kind, button) in [(Lists.Kind.plain, "number"), (.varied, "name"), (.grid, "number")] {
            let built = Built()
            let screen = screen(kind, Model(), built)
            #expect(!built.rows.contains(500))
            try screen.click(button)
            screen.settle()
            let text = try #require(screen.hosting.presentedItems.first {
                if case .text("row 500", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
            })
            let height = kind == .varied ? varied(500) : 20
            #expect(abs(text.frame.y + text.size.height / 2 - height / 2 - areaTop(screen)) < 1, "\(kind)")
            #expect(built.rows.count < 160, "\(kind) \(built.rows.count)")
        }
    }

    @Test func aScrollWithAnimationGoesThroughTheRowsOnTheWay() throws {
        let clock = Clock()
        let screen = screen(.varied, clock: clock)
        try screen.click("glide")
        #expect(screen.strings.contains("row 0"))
        clock.now += 0.5
        screen.settle()
        let shown = screen.strings.compactMap { $0.hasPrefix("row ") ? Int($0.dropFirst(4)) : nil }
        #expect(shown.contains { (200...300).contains($0) }, "\(shown)")
        #expect(shown.count > 2)
        clock.now += 1
        screen.settle()
        screen.settle()
        #expect(abs(try #require(top(500, in: screen)) - areaTop(screen)) < 1)
    }

    /// Scrolling back over rows that turn out longer or shorter than they were taken to be does not move the others.
    @Test func whatIsShownStaysWhileTheRowsAboveAreMade() throws {
        let screen = screen(.varied)
        try screen.click("name")
        for _ in 0..<60 {
            let before = Dictionary(screen.texts.map { ($0.string, $0.y) }, uniquingKeysWith: { a, _ in a })
            screen.scroll(y: 30)
            let moved = screen.texts.compactMap { text in text.string.hasPrefix("row ") ? before[text.string].map { text.y - $0 } : nil }
            #expect(!moved.isEmpty)
            #expect(moved.allSatisfy { abs($0 - 30) < 0.5 }, "\(moved)")
        }
    }

    @Test func aRowKeepsItsStateWhileItIsAway() throws {
        let screen = screen(.plain)
        try screen.click("row 2")
        #expect(screen.strings.contains("row 2 pressed"))
        screen.scroll(y: -5_000)
        screen.settle()
        #expect(!screen.strings.contains("row 2 pressed"))
        screen.scroll(y: 100_000)
        screen.settle()
        #expect(screen.strings.contains("row 2 pressed"))
    }

    @Test func theRowsFollowTheData() throws {
        let model = Model(), built = Built()
        let screen = screen(.plain, model, built)
        model.rows.insert(contentsOf: [5000, 5001], at: 1)
        screen.settle()
        let order = screen.texts.filter { $0.string.hasPrefix("row ") }.sorted { $0.y < $1.y }.map(\.string)
        #expect(order.prefix(4) == ["row 0", "row 5,000", "row 5,001", "row 1"])
        model.rows.removeFirst(990)
        screen.settle()
        #expect(screen.strings.contains("row 988") && screen.strings.contains("row 997") && !screen.strings.contains("row 0"))
        model.rows = []
        screen.settle()
        #expect(!screen.strings.contains { $0.hasPrefix("row ") })
        model.rows = Array(0..<1000)
        screen.settle()
        #expect(screen.strings.contains("row 0") && screen.strings.contains("row 5") && built.rows.count < 80)
    }

    private struct Asking: View {
        @State private var rows = Array(0..<100)
        @State private var asked = 0

        var body: some View {
            ScrollViewReader { proxy in
                VStack(spacing: 0) {
                    Button("after") { rows.insert(contentsOf: 1000..<1010, at: 0); proxy.scrollTo(50, anchor: .top) }
                    Button("before") { proxy.scrollTo(2000, anchor: .top); rows += 2000..<2050 }
                    Button("twice") { proxy.scrollTo(10, anchor: .top); proxy.scrollTo(70, anchor: .top) }
                    Button("change") { asked += 1 }
                    ScrollView {
                        VStack(spacing: 0) { ForEach(rows, id: \.self) { Text(verbatim: "row \($0)").frame(height: 20) } }
                    }.frame(height: 200)
                }
                .onChange(of: asked) { proxy.scrollTo(30, anchor: .top) }
            }
        }
    }

    /// The request finds what changed along with it, whatever comes first.
    @Test func scrollToWaitsForWhatChangesWithIt() throws {
        let screen = Screen(Asking(), width: 240, height: 300)
        func distance(_ row: Int) throws -> Double {
            let text = try #require(screen.hosting.presentedItems.first {
                if case .text("row \(row)", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
            })
            let area = try #require(screen.hosting.presentedItems.first {
                if case .hitRegion(let region)? = $0.content { region.kind == .scroll } else { false }
            })
            return text.frame.y + text.size.height / 2 - 10 - area.frame.y
        }
        for (button, row) in [("after", 50), ("before", 2000), ("twice", 70), ("change", 30)] {
            try screen.click(button)
            screen.settle()
            #expect(abs(try distance(row)) < 1, "\(button)")
        }
    }
}
#endif
