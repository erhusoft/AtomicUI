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
}
#endif
