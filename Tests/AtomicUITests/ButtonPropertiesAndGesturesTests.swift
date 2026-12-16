import Testing
import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#elseif canImport(WinCoreGraphics)
import WinCoreGraphics
#endif
import AtomicCore
@testable import AtomicUI

@Suite("ButtonPropertiesAndGesturesTests")
struct ButtonPropertiesAndGesturesTests {

    @Test("ButtonRole equality and values")
    func testButtonRole() {
        let cancel = ButtonRole.cancel
        let destructive = ButtonRole.destructive

        #expect(cancel == .cancel)
        #expect(destructive == .destructive)
        #expect(cancel != destructive)
    }

    @Test("ButtonBorderShape kinds and path generation")
    func testButtonBorderShape() {
        let automatic = ButtonBorderShape.automatic
        let capsule = ButtonBorderShape.capsule
        let rounded = ButtonBorderShape.roundedRectangle
        let customRounded = ButtonBorderShape.roundedRectangle(radius: 8.0)
        let circle = ButtonBorderShape.circle

        #expect(automatic == .automatic)
        #expect(capsule == .capsule)
        #expect(rounded == .roundedRectangle)
        #expect(circle == .circle)
        #expect(customRounded != rounded)

        let rect = LayoutRect(origin: .zero, size: LayoutSize(width: 100, height: 50))
        let pathCapsule = capsule.path(in: rect)
        #expect(pathCapsule.boundingRect.size.width > 0)

        let pathCircle = circle.path(in: rect)
        #expect(pathCircle.boundingRect.size.width > 0)

        let buttonBorderShape: ButtonBorderShape = .buttonBorder
        #expect(buttonBorderShape == .automatic)
    }

    @Test("ButtonRepeatBehavior equality and hashing")
    func testButtonRepeatBehavior() {
        let auto = ButtonRepeatBehavior.automatic
        let enabled = ButtonRepeatBehavior.enabled
        let disabled = ButtonRepeatBehavior.disabled

        #expect(auto == .automatic)
        #expect(enabled == .enabled)
        #expect(disabled == .disabled)
        #expect(enabled != disabled)

        var set = Set<ButtonRepeatBehavior>()
        set.insert(auto)
        set.insert(enabled)
        set.insert(disabled)
        #expect(set.count == 3)
    }

    @Test("BadgeProminence equality and hashing")
    func testBadgeProminence() {
        let standard = BadgeProminence.standard
        let decreased = BadgeProminence.decreased
        let increased = BadgeProminence.increased

        #expect(standard == .standard)
        #expect(decreased == .decreased)
        #expect(increased == .increased)
        #expect(standard != increased)

        var set = Set<BadgeProminence>()
        set.insert(standard)
        set.insert(decreased)
        set.insert(increased)
        #expect(set.count == 3)
    }

    @Test("View modifiers for button properties and gestures")
    @MainActor
    func testViewModifiers() {
        let view = Button("Test") {}
            .buttonBorderShape(.capsule)
            .buttonRepeatBehavior(.enabled)
            .badgeProminence(.increased)
            ._onButtonGesture(pressing: { _ in }) {
                // action
            }

        #expect(view != nil)
    }
}
