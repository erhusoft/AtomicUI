import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Window System, Internal Modifiers, and Accessibility Rotor Types Tests")
@MainActor
struct WindowSystemAndInternalModifiersTests {

    @Test("WindowLayoutRoot, WindowLevel, WindowManagerRole, WindowProxy")
    @MainActor
    func testWindowManagementTypes() {
        let root = WindowLayoutRoot()
        let _ = root.body

        let level = WindowLevel.normal
        #expect(level == .normal)
        #expect(WindowLevel.floating == .floating)

        let role = WindowManagerRole.automatic
        #expect(role == .automatic)

        let proxy = WindowProxy()
        #expect(type(of: proxy) == WindowProxy.self)
    }

    @Test("WindowResizability, WindowToolbarFullScreenVisibility, WindowVisibilityToggle")
    @MainActor
    func testWindowResizabilityAndVisibility() {
        let resizability = WindowResizability.automatic
        #expect(resizability == .automatic)
        #expect(WindowResizability.contentSize == .contentSize)

        let visibility = WindowToolbarFullScreenVisibility.automatic
        #expect(visibility == .automatic)

        let toggle = WindowVisibilityToggle()
        let _ = toggle.body
    }

    @Test("WorldAlignmentBehavior, WorldTrackingLimitation, WritingToolsBehavior")
    func testWorldAndWritingTools() {
        let align = WorldAlignmentBehavior.automatic
        #expect(align == .automatic)

        let limitation = WorldTrackingLimitation.none
        #expect(limitation == .none)

        let writingTools = WritingToolsBehavior.default
        #expect(writingTools == .default)
    }

    @Test("_AccessibilityIgnoresInvertColorsViewModifier, RotorEntryInputs, and Outputs")
    func testAccessibilityModifiersAndRotorEntries() {
        let mod = _AccessibilityIgnoresInvertColorsViewModifier(active: true)
        #expect(mod.active == true)

        let inputs = _AccessibilityRotorEntryInputs()
        #expect(type(of: inputs) == _AccessibilityRotorEntryInputs.self)

        let outputs = _AccessibilityRotorEntryOutputs()
        #expect(type(of: outputs) == _AccessibilityRotorEntryOutputs.self)
    }

    @Test("_AligningContentProvider, _ContainedScrollViewKey, _DisclosureIndicator")
    @MainActor
    func testInternalContentProvidersAndIndicators() {
        let provider = _AligningContentProvider(alignment: .center)
        #expect(provider.alignment == .center)

        let key = _ContainedScrollViewKey.defaultValue
        #expect(key == nil)

        let indicator = _DisclosureIndicator(isExpanded: true)
        #expect(indicator.isExpanded == true)
        let _ = indicator.body
    }

    @Test("_ConditionalSymbolEffectModifier, _DiscreteSymbolEffectModifier")
    @MainActor
    func testSymbolEffectModifiers() {
        let conditional = _ConditionalSymbolEffectModifier(isActive: true)
        #expect(conditional.isActive == true)

        let discrete = _DiscreteSymbolEffectModifier(triggerCount: 3)
        #expect(discrete.triggerCount == 3)
    }

    @Test("_EmptyScene, _EventDirections, _FlipForRTLEffect, _FocusSystem")
    @MainActor
    func testSceneAndEventSystemTypes() {
        let scene = _EmptyScene()
        #expect(type(of: scene) == _EmptyScene.self)

        var directions: _EventDirections = []
        directions.insert(.left)
        directions.insert(.right)
        #expect(directions.contains(.left))
        #expect(directions.contains(.right))

        let rtl = _FlipForRTLEffect(isRTL: true)
        #expect(rtl.isRTL == true)

        let focusSys = _FocusSystem()
        #expect(type(of: focusSys) == _FocusSystem.self)
    }

    @Test("_GridAlignmentModifier, _GridAnchorModifier, _GridCellSizeModifier")
    func testGridModifiers() {
        let alignMod = _GridAlignmentModifier(alignment: .leading)
        #expect(alignMod.alignment == .leading)

        let anchorMod = _GridAnchorModifier(anchor: .topLeading)
        #expect(anchorMod.anchor == .topLeading)

        let sizeMod = _GridCellSizeModifier(size: CGSize(width: 100, height: 50))
        #expect(sizeMod.size == CGSize(width: 100, height: 50))
    }
}
