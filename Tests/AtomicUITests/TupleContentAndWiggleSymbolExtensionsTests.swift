import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI

@Suite("Tuple Content, Wiggle Symbol Effect, and TypeSelect Traits Batch 64 Tests")
@MainActor
struct TupleContentAndWiggleSymbolExtensionsTests {

    @Test("Test Tuple Containers for Commands, Toolbar, Widget, and Scene")
    @MainActor
    func testTupleContainers() {
        let cmd = TupleCommandContent("Commands Tuple")
        _ = type(of: cmd.body)

        let tb = TupleToolbarContent((ToolbarItem(id: "a") { Text("a") }, ToolbarItem(id: "b") { Text("b") }))
        #expect(tb._entries()?.map(\.id) == ["a", "b"])

        let widget = TupleWidget("Widget Tuple")
        _ = type(of: widget.body)

        let widgetConfig = TupleWidgetConfiguration("Widget Config Tuple")
        _ = type(of: widgetConfig.configurationBody)

        let scene = _TupleScene("Scene Tuple")
        _ = type(of: scene.body)

    }

    @Test("Test TypeSelectEquivalentKey Trait")
    func testTypeSelectEquivalentKey() {
        #expect(TypeSelectEquivalentKey.defaultValue == nil)
    }

    @Test("Test ScrollTransitionConfiguration Threshold")
    func testScrollTransitionThreshold() {
        #expect(ScrollTransitionConfiguration.Threshold.visible(0.5) == .centered)
        #expect(ScrollTransitionConfiguration.Threshold.hidden.interpolated(towards: .visible, amount: 0.5) == .centered)
        #expect(ScrollTransitionConfiguration.animated.threshold(.hidden).threshold == .hidden)
    }

    @Test("Test WiggleSymbolEffect")
    func testWiggleSymbolEffect() {
        let wiggle = WiggleSymbolEffect()
        #expect(wiggle.angle == .degrees(15))

        let customWiggle = wiggle.custom(angle: .degrees(30))
        #expect(customWiggle.angle == .degrees(30))
    }

    @Test("Test TouchBar and Compact Section Spacing Traits")
    func testTouchBarAndSpacingTraits() {
        #expect(TouchBarCustomizationLabelTraitKey.defaultValue == nil)
        #expect(TouchBarItemPresenceTraitKey.defaultValue == true)
        #expect(TouchBarItemPrincipalTraitKey.defaultValue == false)
        #expect(UseCompactSectionSpacingTraitKey.defaultValue == false)
    }
}
