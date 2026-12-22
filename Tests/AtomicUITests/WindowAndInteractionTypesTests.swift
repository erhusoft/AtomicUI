import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Window And Interaction Types Tests")
@MainActor
struct WindowAndInteractionTypesTests {

    @Test("The directions and positions of a frame being resized, and their pointers")
    func frameResizing() {
        #expect(FrameResizeDirection.allCases == [.inward, .outward])
        #expect(FrameResizeDirection.Set.all == [.inward, .outward])
        #expect(FrameResizePosition.allCases.count == 8)
        #expect(PointerStyle.frameResize(position: .top) == .rowResize)
        #expect(PointerStyle.frameResize(position: .leading) == .columnResize)
        #expect(PointerStyle.columnResize(directions: .leading) != .columnResize)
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
