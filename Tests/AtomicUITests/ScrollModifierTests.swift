#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct LongList: View {
    var disabled = false
    var indicators = ScrollIndicatorVisibility.automatic

    var body: some View {
        ScrollView {
            ForEach(1...40, id: \.self) { Text("line \($0)") }
        }
        .scrollDisabled(disabled)
        .scrollIndicators(indicators)
    }
}

@MainActor
private func capsules<V: View>(_ screen: Screen<V>) -> Int {
    screen.hosting.presentedItems.filter { if case .capsule? = $0.content { true } else { false } }.count
}

@MainActor @Suite(.serialized) struct ScrollModifierTests {
    @Test func aScrollViewScrollsUnlessScrollingIsDisabled() {
        let free = Screen(LongList())
        free.scroll(y: -10_000)
        #expect(free.strings.contains("line 40"))
        let fixed = Screen(LongList(disabled: true))
        fixed.scroll(y: -10_000)
        #expect(fixed.strings.contains("line 1") && !fixed.strings.contains("line 40"))
    }

    @Test func hiddenIndicatorsAreNotDrawn() {
        #expect(capsules(Screen(LongList())) == 1)
        #expect(capsules(Screen(LongList(indicators: .visible))) == 1)
        #expect(capsules(Screen(LongList(indicators: .hidden))) == 0)
        #expect(capsules(Screen(LongList(indicators: .never))) == 0)
    }

    @Test func indicatorsCanBeHiddenForOneAxisOnly() {
        let view = ScrollView { ForEach(1...40, id: \.self) { Text("line \($0)") } }
            .scrollIndicators(.hidden, axes: .horizontal)
        #expect(capsules(Screen(view)) == 1)
    }

    /// The knobs of a scroll view of both axes whose bars take `gutter` points.
    private func knobs(gutter: Double) throws -> (vertical: DisplayListItem, horizontal: DisplayListItem) {
        let screen = Screen(ScrollView([.horizontal, .vertical]) {
            Color.clear.frame(width: 400, height: 600)
        }.environment(\._scrollerGutter, gutter), width: 200, height: 120)
        let thumbs = screen.hosting.presentedItems.filter {
            if case .capsule? = $0.content { return true }
            return false
        }
        #expect(thumbs.count == 2)
        return (try #require(thumbs.first { $0.size.width < $0.size.height }), try #require(thumbs.first { $0.size.height < $0.size.width }))
    }

    /// Content that is as wide as it is tall needs no bar once it has the height it is shown with, and the scroll view
    /// is no taller than it, as in SwiftUI of macOS 15.8.3 [O: AtomicUI/Probes, `random-layout`].
    @Test func contentThatFitsAtItsOwnHeightTakesNoBar() throws {
        let long = "A text that is long enough to need more than one line here"
        let screen = Screen(ScrollView(.horizontal) { HStack { Text(long).aspectRatio(1.5, contentMode: .fit) } }
            .environment(\._scrollerGutter, 15), width: 200, height: 150)
        let texts = screen.hosting.presentedItems.filter { if case .text? = $0.content { return true } else { return false } }
        // Offered the height of two lines, the shape of the ratio makes it as narrow as that.
        let text = try #require(texts.first)
        #expect(text.size.width == 48 && text.size.height == 32)
    }

    @Test func macOSIndicatorsUseTheSameThicknessOnBothAxes() throws {
        let (vertical, horizontal) = try knobs(gutter: 0)
        #expect(vertical.size.width == 8 && vertical.frame.x == 190)
        #expect(horizontal.size.height == 8 && horizontal.frame.y == 110)
    }

    @Test func barsWithAStripOfTheirOwnHaveTheKnobInTheMiddle() throws {
        let (vertical, horizontal) = try knobs(gutter: 15)
        #expect(vertical.size.width == 8 && vertical.frame.x == 189)
        #expect(horizontal.size.height == 8 && horizontal.frame.y == 109)
        // Each strip ends where the other begins.
        #expect(vertical.frame.y == 3 && vertical.size.height == 18)
        #expect(horizontal.frame.x == 3 && horizontal.size.width == 81)
    }

    @Test func draggingTheScrollbarScrollsTheContent() throws {
        let screen = Screen(LongList(), width: 200, height: 120)
        #expect(screen.strings.contains("line 1"))
        #expect(!screen.strings.contains("line 40"))
        let thumb = try #require(screen.hosting.presentedItems.first {
            if case .capsule? = $0.content { true } else { false }
        })
        let x = thumb.frame.x + thumb.size.width / 2
        let startY = thumb.frame.y + thumb.size.height / 2
        // Drag the vertical scrollbar thumb to the bottom of the viewport.
        _ = screen.hosting.graphHost?.send(.down(LayoutPoint(x: x, y: startY), time: 0))
        screen.hosting.layout()
        _ = screen.hosting.graphHost?.send(.move(LayoutPoint(x: x, y: 115), time: 0.05))
        screen.hosting.layout()
        _ = screen.hosting.graphHost?.send(.up(LayoutPoint(x: x, y: 115), time: 0.1))
        screen.hosting.layout()
        #expect(screen.strings.contains("line 40"))
    }
}
#endif
