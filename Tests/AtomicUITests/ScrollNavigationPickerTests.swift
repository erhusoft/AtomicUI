#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// A hosting view driven as a window drives it.
@MainActor final class Screen<Content: View> {
    let hosting: NSHostingView<Content>

    init(_ view: Content, width: Double = 240, height: Double = 200) {
        hosting = NSHostingView(rootView: view)
        hosting.appearance = NSAppearance(named: .aqua)
        hosting.viewDidChangeEffectiveAppearance()
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        settle()
    }

    /// Draws again what drawing asked for, as the window does on its next frame.
    func settle() {
        hosting.layout()
        hosting.layout()
    }

    /// The texts that can be seen: those inside the clips around them.
    var texts: [(string: String, x: Double, y: Double)] {
        var clips: [CGRect] = [hosting.bounds]
        var found: [(String, Double, Double)] = []
        for item in hosting.presentedItems {
            let rect = CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
            switch item.content {
            case .beginClip?: clips.append(clips.last!.intersection(rect))
            case .beginMask?, .beginBlend?, .beginShadow?, .beginBlur?, .beginColorMatrix?, .beginOpacity?, .beginScale?, .beginTransform?, .beginAnimation?, .beginTransition?: clips.append(clips.last!)
            case .endEffect?: clips.removeLast()
            case .text(let string, _, _, _, _, _, _, _, _)?:
                if clips.last!.intersects(rect) { found.append((string, item.frame.x, item.frame.y)) }
            default: break
            }
        }
        return found
    }

    var strings: [String] { texts.map(\.string) }

    func click(x: Double, y: Double) {
        let point = LayoutPoint(x: x, y: y)
        _ = hosting.graphHost?.send(.down(point, time: 0))
        _ = hosting.graphHost?.send(.up(point, time: 0.05))
        settle()
    }

    func click(_ string: String) throws {
        let text = try #require(texts.last { $0.string == string })
        click(x: text.x + 2, y: text.y + 2)
    }

    func scroll(x: Double = 0, y: Double = 0, at point: (Double, Double) = (120, 100)) {
        _ = hosting.graphHost?.send(scrollAt: LayoutPoint(x: point.0, y: point.1), deltaX: x, deltaY: y)
        hosting.layout()
    }
}

private final class Log {
    var tapped: [Int] = []
    var menus: [(titles: [String], selected: Int?, choose: (Int) -> Void)] = []
}

private struct Rows: View {
    let log: Log
    var body: some View {
        VStack(spacing: 0) {
            Text("Header")
            ScrollView {
                ForEach(1...30, id: \.self) { row in
                    Button("row \(row)") { log.tapped.append(row) }
                }
            }
            .frame(height: 100)
            Text("Footer")
        }
    }
}

private struct Detail: View {
    @Environment(\.dismiss) private var dismiss
    @State private var count = 0

    var body: some View {
        VStack {
            Text("Detail page")
            Button("count \(count)") { count += 1 }
            Button("Close") { dismiss() }
        }
        .navigationTitle("Second")
    }
}

private struct Pages: View {
    @State private var visits = 0

    var body: some View {
        NavigationStack {
            VStack {
                Button("visits \(visits)") { visits += 1 }
                NavigationLink("Go to detail", destination: Detail())
            }
            .navigationTitle("Home")
        }
    }
}

private struct Fruit<Style: PickerStyle>: View {
    @State private var choice = 1
    let style: Style

    var body: some View {
        VStack {
            Picker("Fruit", selection: $choice) {
                Text("Apple").tag(1)
                Text("Pear").tag(2)
            }
            .pickerStyle(style)
            Text("chosen \(choice)")
        }
    }
}

@MainActor @Suite(.serialized) struct ScrollNavigationPickerTests {
    @Test func scrollViewShowsWhatFitsAndScrolls() throws {
        let log = Log()
        let screen = Screen(Rows(log: log))
        #expect(screen.strings.contains("row 1") && !screen.strings.contains("row 30"))
        let header = try #require(screen.texts.first { $0.string == "Header" })
        screen.scroll(y: -10_000)
        #expect(screen.strings.contains("row 30") && !screen.strings.contains("row 1"))
        // What is around it stays.
        #expect(screen.texts.first { $0.string == "Header" }?.y == header.y)
        screen.scroll(y: 10_000)
        #expect(screen.strings.contains("row 1"))
    }

    @Test func whatIsScrolledOutOfSightCannotBeClicked() throws {
        let log = Log()
        let screen = Screen(Rows(log: log))
        screen.scroll(y: -60)
        let footer = try #require(screen.texts.first { $0.string == "Footer" })
        screen.click(x: 120, y: footer.y + 4)
        #expect(log.tapped.isEmpty)
        try screen.click("row 5")
        #expect(log.tapped == [5])
    }

    @Test func aLinkShowsItsDestinationAndBackReturnsToTheSameRoot() throws {
        let screen = Screen(Pages())
        #expect(screen.strings.contains("Home"))
        try screen.click("visits 0")
        try screen.click("Go to detail")
        #expect(screen.strings.contains("Detail page") && screen.strings.contains("Second"))
        #expect(!screen.strings.contains("Go to detail"))
        try screen.click("count 0")
        #expect(screen.strings.contains("count 1"))
        try screen.click("‹ Back")
        #expect(screen.strings.contains("visits 1") && screen.strings.contains("Home"))
        #expect(!screen.strings.contains("Detail page"))
        // A new visit starts afresh, and can close itself.
        try screen.click("Go to detail")
        #expect(screen.strings.contains("count 0"))
        try screen.click("Close")
        #expect(screen.strings.contains("Go to detail"))
    }

    @Test func aMenuPickerShowsTheNameAndOffersTheOptions() throws {
        let log = Log()
        let screen = Screen(Fruit(style: MenuPickerStyle()))
        screen.hosting.optionMenuPresenter = { titles, selected, choose in log.menus.append((titles, selected, choose)) }
        screen.hosting.layout()
        #expect(screen.strings.contains("Apple") && !screen.strings.contains("Pear"))
        try screen.click("Apple")
        let menu = try #require(log.menus.last)
        #expect(menu.titles == ["Apple", "Pear"] && menu.selected == 0)
        menu.choose(1)
        screen.hosting.layout()
        #expect(screen.strings.contains("Pear") && screen.strings.contains("chosen 2"))
    }

    @Test func aSegmentedPickerSetsTheOptionThatIsClicked() throws {
        let screen = Screen(Fruit(style: SegmentedPickerStyle()))
        let apple = try #require(screen.texts.first { $0.string == "Apple" })
        let pear = try #require(screen.texts.first { $0.string == "Pear" })
        #expect(apple.y == pear.y && apple.x < pear.x)
        try screen.click("Pear")
        #expect(screen.strings.contains("chosen 2"))
    }

    @Test func aRadioPickerSetsTheOptionThatIsClicked() throws {
        let screen = Screen(Fruit(style: RadioGroupPickerStyle()))
        try screen.click("Pear")
        #expect(screen.strings.contains("chosen 2"))
    }

    @Test func listRowsAreAlignedToTheLeadingEdge() throws {
        let screen = Screen(List { Text("a"); Text("a longer row") })
        let xs = screen.texts.map(\.x)
        #expect(xs.count == 2 && xs[0] == xs[1] && xs[0] < 20)
        #expect((screen.texts.first?.y ?? 100) < 20)
    }
}
#endif
