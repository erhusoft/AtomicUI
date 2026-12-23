import Testing
import AtomicCore
@testable import AtomicUI

@Suite("AccessibilityModifiersTests")
@MainActor
struct AccessibilityModifiersTests {
    @Test
    func testAccessibilityAttachmentModifiersChaining() {
        let view = Text("Submit")
            .accessibilityLabel("Submit Button")
            .accessibilityValue("Ready")
            .accessibilityHint("Double tap to submit your answers")
            .accessibilityIdentifier("submit_button_id")
            .accessibilityAddTraits([.isButton, .startsMediaSession])
            .accessibilityHidden(false)
            .accessibilityHeading(.h2)
            .accessibilityRespondsToUserInteraction(true)

        #expect(view.modifier.label != nil)
        #expect(view.modifier.value != nil)
        #expect(view.modifier.hint != nil)
        #expect(view.modifier.identifier == "submit_button_id")
        #expect(view.modifier.traits.contains(.isButton))
        #expect(view.modifier.traits.contains(.startsMediaSession))
        #expect(view.modifier.isHidden == false)
        #expect(view.modifier.headingLevel == .h2)
        #expect(view.modifier.respondsToUserInteraction == true)
    }

    @Test
    func testAccessibilityTypesInAtomicUI() {
        #expect(AccessibilityActionCategory.edit != .default)
        #expect(AccessibilityActionKind.delete != .default)
        #expect(AccessibilityActionKind(named: Text("Abrir")) == AccessibilityActionKind(named: Text("Abrir")))

        var tech = AccessibilityTechnologies.voiceOver
        #expect(tech.contains(.voiceOver))
        tech.insert(.switchControl)
        #expect(tech.contains(.switchControl))

        let touchOptions: AccessibilityDirectTouchOptions = [.silentOnTouch, .requiresActivation]
        #expect(touchOptions.contains(.silentOnTouch))

        let childBehavior = AccessibilityChildBehavior.combine
        #expect(childBehavior == .combine)
    }
}
