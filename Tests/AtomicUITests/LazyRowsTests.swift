#if os(macOS)
import AppKit
import AtomicGraph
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

private struct Field: View {
    let index: Int
    let built: Built
    @State private var text = ""

    var body: some View {
        let _ = built.rows.insert(index)
        HStack(spacing: 0) {
            Text(verbatim: "row \(index)")
            TextField("name", text: $text).frame(width: 80)
        }.frame(height: 20)
    }
}

private struct Holding: View {
    final class Note { var text = "" }
    let index: Int
    let built: Built
    @State private var note = Note()

    var body: some View {
        let _ = built.rows.insert(index)
        Text(verbatim: "row \(index)\(note.text)").frame(height: 20)
    }
}

/// Of each height, so that the rows not made are not as long as they are taken to be.
private func varied(_ index: Int) -> Double { Double(20 + (index * 37) % 60) }

private struct Lists: View {
    enum Kind { case plain, varied, sections, grid, tiles, columns, fields, objects, group, eager }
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
        case .tiles:
            LazyVGrid(columns: [GridItem(.flexible()), GridItem(.flexible())], spacing: 0) {
                ForEach(model.rows, id: \.self) { Row(index: $0, built: built, height: varied($0)) }
            }
        case .columns:
            LazyHStack(spacing: 0) {
                ForEach(model.rows, id: \.self) { index in Row(index: index, built: built).frame(width: 80) }
            }
        case .fields:
            LazyVStack(spacing: 0) { ForEach(model.rows, id: \.self) { Field(index: $0, built: built) } }
        case .objects:
            LazyVStack(spacing: 0) { ForEach(model.rows, id: \.self) { Holding(index: $0, built: built) } }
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

@Observable private final class Away {
    var rows = Array(0..<1000)
    var title = "old"
}

private final class Presses: ObservableObject {
    var count = 0
}

private final class Diary {
    /// How often the objects of each row were pressed.
    var pressed: [Int: [Int]] = [:]
    var events: [String] = []
}

/// Rows that have more to remember than a value.
private struct Remembering: View {
    struct Row: View {
        let index: Int
        let away: Away
        let diary: Diary
        @State private var own = Presses()
        @StateObject private var watched = Presses()
        @State private var text = ""

        var body: some View {
            HStack(spacing: 0) {
                Button("press \(index) \(away.title)") {
                    own.count += 1
                    watched.count += 1
                    diary.pressed[index] = [own.count, watched.count]
                }.buttonStyle(.plain)
                TextField("field \(index)", text: $text).frame(width: 80)
            }.frame(height: 20)
        }
    }

    let away: Away
    let diary: Diary

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) { ForEach(away.rows, id: \.self) { Row(index: $0, away: away, diary: diary) } }
        }.frame(height: 200)
    }
}

private final class Tally: ObservableObject {
    @Published var count = 0
}

@Observable private final class Plan {
    var isOn = true
    var items = ["x", "y"]
}

private final class Later {
    var writes: [Int: (String) -> Void] = [:]
}

/// Rows with state in all the parts that a row may have.
private struct Parts: View {
    struct Counter: View {
        let name: String
        @State private var count = 0

        var body: some View { Button("\(name) \(count)") { count += 1 }.buttonStyle(.plain).frame(width: 60) }
    }

    struct Row: View {
        let index: Int
        let plan: Plan
        let later: Later
        @StateObject private var tally = Tally()
        @State private var word = "early"

        var body: some View {
            HStack(spacing: 0) {
                Counter(name: "a\(index)")
                if plan.isOn { Counter(name: "on\(index)") } else { Counter(name: "off\(index)") }
                ForEach(plan.items, id: \.self) { Counter(name: "\($0)\(index)") }
                Button("tally\(index) \(tally.count)") { tally.count += 1 }.buttonStyle(.plain).frame(width: 60)
                Text(verbatim: "\(word)\(index)").frame(width: 60)
            }
            .frame(height: 20)
            .onAppear { later.writes[index] = { word = $0 } }
        }
    }

    let plan: Plan
    let later: Later

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) { ForEach(0..<1000, id: \.self) { Row(index: $0, plan: plan, later: later) } }
        }.frame(height: 200)
    }
}

/// Lazy rows inside those of another lazy stack.
private struct Shelves: View {
    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<300, id: \.self) { shelf in
                    ScrollView(.horizontal) {
                        LazyHStack(spacing: 0) {
                            ForEach(0..<100, id: \.self) { Parts.Counter(name: "s\(shelf)-\($0)") }
                        }
                    }.frame(height: 40)
                }
            }
        }.frame(height: 200)
    }
}

private struct Coming: View {
    let diary: Diary

    var body: some View {
        ScrollView {
            LazyVStack(spacing: 0) {
                ForEach(0..<1000, id: \.self) { row in
                    Text(verbatim: "row \(row)").frame(height: 20)
                        .onAppear { if row == 3 { diary.events.append("appears") } }
                        .onDisappear { if row == 3 { diary.events.append("goes") } }
                }
            }
        }.frame(height: 200)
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

    /// However many rows were seen, there are only those around what is shown.
    @Test(arguments: [Lists.Kind.plain, .varied, .sections, .grid, .tiles, .columns, .fields, .objects])
    private func rowsFarAwayAreReleased(_ kind: Lists.Kind) throws {
        let built = Built()
        let screen = screen(kind, Model(), built)
        let graph = try #require(screen.hosting.graphHost?.data.graph)
        func scroll(_ steps: Int) {
            for _ in 0..<steps {
                screen.scroll(x: kind == .columns ? -100 : 0, y: kind == .columns ? 0 : -100)
                screen.settle()
            }
        }
        scroll(30)
        let few = graph.counter(for: .nodes), seen = built.rows.count
        scroll(60)
        let many = graph.counter(for: .nodes)
        #expect(built.rows.count > seen + 60)
        #expect(Double(many) < Double(few) * 1.4, "\(few) \(many)")
        // Back at the start, the first ones are made again. A grid keeps its first lines.
        let first = kind == .grid || kind == .tiles ? 5 : 1
        built.rows = []
        screen.scroll(x: 1_000_000, y: 1_000_000)
        screen.settle()
        #expect(screen.strings.contains("row \(first)") && built.rows.contains(first))
    }

    /// Released rows forget their individual heights and estimate their room from accumulated averages on large jumps,
    /// while returning to the start snaps back to row 0, as in SwiftUI of macOS 15.8.3
    /// [O: AtomicUI/Probes, `lazy-grids`, native/lazy-grids.txt:141,153,159,165,171,177,183,189].
    @Test(arguments: [Lists.Kind.varied, .tiles]) private func releasedRowsLeaveTheirRoom(_ kind: Lists.Kind) throws {
        let screen = screen(kind)
        for _ in 0..<120 {
            screen.scroll(y: -150)
            screen.settle()
        }
        // Jumping back to the start snaps row 0 back to the top.
        screen.scroll(y: 1_000_000)
        screen.settle()
        #expect(screen.strings.contains("row 0"))
        let lengths = kind == .varied ? (0..<1000).map(varied)
            : stride(from: 0, to: 1000, by: 2).map { max(varied($0), varied($0 + 1)) }
        let line = kind == .varied ? 500 : 250
        screen.scroll(y: -lengths[..<line].reduce(0, +))
        screen.settle()
        let shown = screen.strings.compactMap { $0.hasPrefix("row ") ? Int($0.dropFirst(4)) : nil }
        #expect(!shown.isEmpty)
        #expect(shown.allSatisfy { (400...600).contains($0) }, "\(kind) \(shown)")
    }

    @Test func theObjectsOfARowAreTheSameAfterBeingAway() throws {
        let away = Away(), diary = Diary()
        let screen = Screen(Remembering(away: away, diary: diary), width: 240, height: 300)
        try screen.click("press 3 old")
        #expect(diary.pressed[3] == [1, 1])
        for _ in 0..<60 { screen.scroll(y: -100); screen.settle() }
        // What changes meanwhile is seen on the way back.
        away.title = "new"
        screen.settle()
        for _ in 0..<60 { screen.scroll(y: 100); screen.settle() }
        #expect(!screen.strings.contains("press 3 old"))
        try screen.click("press 3 new")
        #expect(diary.pressed[3] == [2, 2])
    }

    @Test func aRowThatIsRemovedWhileItIsAwayIsForgotten() throws {
        let away = Away(), diary = Diary()
        let screen = Screen(Remembering(away: away, diary: diary), width: 240, height: 300)
        try screen.click("press 3 old")
        for _ in 0..<30 { screen.scroll(y: -100); screen.settle() }
        away.rows.remove(at: 3)
        screen.settle()
        away.rows.insert(3, at: 3)
        screen.settle()
        screen.scroll(y: 1_000_000)
        screen.settle()
        try screen.click("press 3 old")
        #expect(diary.pressed[3] == [1, 1])
    }

    @Test func aRowWithTheKeyboardKeepsItWhileItIsAway() throws {
        let away = Away(), diary = Diary()
        let screen = Screen(Remembering(away: away, diary: diary), width: 240, height: 300)
        try screen.click("field 2")
        for _ in 0..<60 { screen.scroll(y: -100); screen.settle() }
        for _ in 0..<60 { screen.scroll(y: 100); screen.settle() }
        screen.hosting.insertText("typed", replacementRange: NSRange(location: NSNotFound, length: 0))
        screen.settle()
        #expect(screen.strings.contains("typed"))
    }

    private func away<Content: View>(_ screen: Screen<Content>, back: Bool = false) {
        for _ in 0..<60 {
            screen.scroll(y: back ? 100 : -100)
            screen.settle()
        }
    }

    @Test func whatIsInEachPartOfARowGoesBackToItsPlace() throws {
        let plan = Plan()
        let screen = Screen(Parts(plan: plan, later: Later()), width: 500, height: 300)
        for name in ["a3 0", "on3 0", "on3 1", "y3 0", "tally3 0"] { try screen.click(name) }
        let nodes = try #require(screen.hosting.graphHost?.data.graph.counter(for: .nodes))
        away(screen)
        #expect(!screen.strings.contains { $0.hasPrefix("a3 ") })
        // The row is not there, and its parts are others when it is made again.
        #expect(try #require(screen.hosting.graphHost?.data.graph.counter(for: .nodes)) < nodes * 8)
        plan.items = ["z", "y", "x"]
        away(screen, back: true)
        for text in ["a3 1", "on3 2", "x3 0", "y3 1", "z3 0", "tally3 1"] { #expect(screen.strings.contains(text), "\(text)") }
        // What was given back works as before.
        for name in ["a3 1", "y3 1", "tally3 1"] { try screen.click(name) }
        for text in ["a3 2", "y3 2", "tally3 2", "a2 0", "a4 0"] { #expect(screen.strings.contains(text), "\(text)") }
    }

    @Test func anAlternativeThatWasNotTakenBeginsAfresh() throws {
        let plan = Plan()
        let screen = Screen(Parts(plan: plan, later: Later()), width: 500, height: 300)
        try screen.click("on3 0")
        try screen.click("a3 0")
        away(screen)
        plan.isOn = false
        away(screen, back: true)
        #expect(screen.strings.contains("off3 0") && screen.strings.contains("a3 1"))
        plan.isOn = true
        screen.settle()
        #expect(screen.strings.contains("on3 0") && screen.strings.contains("a3 1"))
    }

    /// As when a row asks for an image that comes once it is far away.
    @Test func whatIsWrittenWhileARowIsAwayIsThereWhenItComesBack() throws {
        let later = Later()
        let screen = Screen(Parts(plan: Plan(), later: later), width: 500, height: 300)
        #expect(screen.strings.contains("early3"))
        let write = try #require(later.writes[3])
        away(screen)
        write("late")
        screen.settle()
        away(screen, back: true)
        #expect(screen.strings.contains("late3") && screen.strings.contains("early4"))
        write("last")
        screen.settle()
        #expect(screen.strings.contains("last3"))
    }

    @Test func lazyRowsInsideOthersRememberToo() throws {
        let screen = Screen(Shelves(), width: 300, height: 300)
        try screen.click("s2-1 0")
        away(screen)
        away(screen, back: true)
        let few = try #require(screen.hosting.graphHost?.data.graph.counter(for: .nodes))
        #expect(screen.strings.contains("s2-1 1") && screen.strings.contains("s1-1 0"))
        try screen.click("s2-1 1")
        #expect(screen.strings.contains("s2-1 2"))
        away(screen)
        #expect(try #require(screen.hosting.graphHost?.data.graph.counter(for: .nodes)) < few * 2)
    }

    @Test func aRowAppearsAndGoesOnceEachTime() {
        let diary = Diary()
        let screen = Screen(Coming(diary: diary), width: 240, height: 300)
        for _ in 0..<60 { screen.scroll(y: -100); screen.settle() }
        #expect(diary.events == ["appears", "goes"])
        for _ in 0..<60 { screen.scroll(y: 100); screen.settle() }
        #expect(diary.events == ["appears", "goes", "appears"])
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
