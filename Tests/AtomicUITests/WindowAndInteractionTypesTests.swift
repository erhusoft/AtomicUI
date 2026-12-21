import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Window And Interaction Types Tests")
@MainActor
struct WindowAndInteractionTypesTests {

    @Test("FrameResizeDirection cases and raw values")
    func frameResizeDirectionCases() {
        let directions: [FrameResizeDirection] = [
            .leading, .trailing, .top, .bottom,
            .topLeading, .topTrailing, .bottomLeading, .bottomTrailing
        ]
        #expect(directions.count == 8)
        #expect(FrameResizeDirection.leading.rawValue == "leading")
        #expect(FrameResizeDirection.trailing.rawValue == "trailing")
    }

    @Test("FrameResizePosition cases and coordinates")
    func frameResizePositionCases() {
        let positions: [FrameResizePosition] = [
            .topLeading, .top, .topTrailing,
            .leading, .center, .trailing,
            .bottomLeading, .bottom, .bottomTrailing
        ]
        #expect(positions.count == 9)
        #expect(FrameResizePosition.center.rawValue == "center")
    }

    @Test("TouchBarItemPresence cases")
    func touchBarItemPresenceCases() {
        let presences: [TouchBarItemPresence] = [.required, .optional]
        #expect(presences.count == 2)
        #expect(TouchBarItemPresence.required.rawValue == 0)
        #expect(TouchBarItemPresence.optional.rawValue == 1)
    }

    @Test("AutomaticHoverEffect basics")
    func automaticHoverEffectBasics() {
        let effect = AutomaticHoverEffect()
        #expect(type(of: effect) == AutomaticHoverEffect.self)
    }

    @Test("AutomaticImmersionStyle basics")
    func automaticImmersionStyleBasics() {
        let style = AutomaticImmersionStyle()
        #expect(type(of: style) == AutomaticImmersionStyle.self)
    }

    @Test("AutomaticMenuBarExtraStyle basics")
    func automaticMenuBarExtraStyleBasics() {
        let style = AutomaticMenuBarExtraStyle()
        #expect(type(of: style) == AutomaticMenuBarExtraStyle.self)
    }

    @Test("AlternatingRowBackgroundBehavior basics")
    func alternatingRowBackgroundBehaviorBasics() {
        let disabled = AlternatingRowBackgroundBehavior.disabled
        let enabled = AlternatingRowBackgroundBehavior.enabled
        let automatic = AlternatingRowBackgroundBehavior.automatic
        #expect(disabled != enabled)
        #expect(automatic == AlternatingRowBackgroundBehavior.automatic)
    }
}
