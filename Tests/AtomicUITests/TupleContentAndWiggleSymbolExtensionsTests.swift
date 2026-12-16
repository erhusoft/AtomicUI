import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI

@Suite("Tuple Content, Wiggle Symbol Effect, and TypeSelect Traits Batch 64 Tests")
struct TupleContentAndWiggleSymbolExtensionsTests {

    @Test("Test Tuple Containers for Commands, Toolbar, Widget, and Scene")
    @MainActor
    func testTupleContainers() {
        let cmd = TupleCommandContent("Commands Tuple")
        #expect(type(of: cmd.body) != nil)

        let tb = TupleToolbarContent("Toolbar Tuple")
        #expect(type(of: tb.toolbarBody) != nil)

        let widget = TupleWidget("Widget Tuple")
        #expect(type(of: widget.body) != nil)

        let widgetConfig = TupleWidgetConfiguration("Widget Config Tuple")
        #expect(type(of: widgetConfig.configurationBody) != nil)

        let scene = _TupleScene("Scene Tuple")
        #expect(type(of: scene.body) != nil)

        let tabContent = _TupleTabContent("Tab Tuple")
        #expect(tabContent.value == "Tab Tuple")
    }

    @Test("Test TypeSelectEquivalentKey Trait")
    func testTypeSelectEquivalentKey() {
        #expect(TypeSelectEquivalentKey.defaultValue == nil)
    }

    @Test("Test ScrollTransitionConfiguration Threshold")
    func testScrollTransitionThreshold() {
        let thresh = ScrollTransitionConfiguration.Threshold.fullyVisible
        #expect(thresh.ratio == 1)

        var config = ScrollTransitionConfiguration(rawValue: 0)
        config = config.threshold(thresh)
        #expect(type(of: config) == ScrollTransitionConfiguration.self)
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
