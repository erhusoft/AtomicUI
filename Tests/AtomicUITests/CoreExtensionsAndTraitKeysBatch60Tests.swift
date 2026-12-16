import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI

@Suite("Core Extensions and Trait Keys Batch 60 Tests")
struct CoreExtensionsAndTraitKeysBatch60Tests {

    @Test("Test Accessibility Rotor Content Extensions")
    func testAccessibilityRotorContentExtensions() {
        let optionalContent = AccessibilityOptionalRotorContent(entry: AccessibilityRotorEntry(Text("Optional"), id: "opt1"))
        #expect(optionalContent.entry?.id == "opt1")

        let tupleContent = AccessibilityTupleRotorContent(
            first: AccessibilityRotorEntry(Text("First"), id: "tup1"),
            second: AccessibilityRotorEntry(Text("Second"), id: "tup2")
        )
        #expect(tupleContent.first.id == "tup1")
        #expect(tupleContent.second.id == "tup2")
    }

    @Test("Test Actions and Layout Provider Extensions")
    func testActionsAndLayoutProvider() {
        let actions = Actions()
        #expect(actions.allActions.isEmpty)

        let layout = AligningContentProviderLayout()
        #expect(layout.alignment == .center)

        let compositorStorage = AnyCompositorContentStorageBase()
        #expect(compositorStorage.id != nil)
    }

    @Test("Test AttributedString and Attributes Extensions")
    func testAttributedStringAndAttributes() {
        let attrString = AttributedString("SwiftUI Parity")
        #expect(attrString.description.contains("SwiftUI Parity"))

        let attributes = Attributes()
        #expect(attributes.count == 0)

        let cache = Cache()
        #expect(cache.isEmpty)
    }

    @Test("Test Trait Keys: RowBackground, Container, Selection, TouchBar")
    func testTraitKeys() {
        #expect(ClipsListRowBackgroundTraitKey.defaultValue == false)
        #expect(ContainerBackgroundTraitKey.defaultValue == false)
        #expect(IsCollapsibleTraitKey.defaultValue == true)
        #expect(IsDeleteDisabledTraitKey.defaultValue == false)
        #expect(IsMoveDisabledTraitKey.defaultValue == false)
        #expect(IsSelectionEnabledTraitKey.defaultValue == true)
        #expect(ItemProviderTraitKey.defaultValue == nil)
        #expect(KeyboardShortcutPickerOptionTraitKey.defaultValue == false)
        #expect(ListItemTintTraitKey.defaultValue == nil)
        #expect(ListRowBackgroundTraitKey.defaultValue == nil)
        #expect(ListRowInsetsTraitKey.defaultValue == nil)
        #expect(ListRowPlatterColorTraitKey.defaultValue == nil)
        #expect(ListSectionSpacingTraitKey.defaultValue == nil)
        #expect(NavigationSplitViewExtraWidePrimaryColumnTraitKey.defaultValue == false)
        #expect(NavigationSplitViewOpaqueBackgroundTraitKey.defaultValue == false)
        #expect(OnDeleteTraitKey.defaultValue == nil)
        #expect(OnMoveClipBackgroundTraitKey.defaultValue == false)
        #expect(OnMoveTraitKey.defaultValue == nil)
        #expect(PreviewContextTraitKey.defaultValue == nil)
        #expect(PreviewDeviceTraitKey.defaultValue == nil)
        #expect(PreviewDisplayNameTraitKey.defaultValue == nil)
        #expect(PreviewInterfaceOrientationTraitKey.defaultValue == nil)
        #expect(PreviewLayoutTraitKey.defaultValue == nil)
        #expect(ShouldExpandAllTraitKey.defaultValue == false)
        #expect(TouchBarCustomizationLabelTraitKey.defaultValue == nil)
        #expect(TouchBarItemPresenceTraitKey.defaultValue == true)
        #expect(TouchBarItemPrincipalTraitKey.defaultValue == false)
        #expect(UseCompactSectionSpacingTraitKey.defaultValue == false)
    }

    @Test("Test CodableRepresentation, Configuration, Offset, and Context")
    func testRepresentationConfigOffsetContext() {
        let codableRep = CodableRepresentation(data: Data([0x01, 0x02]))
        #expect(codableRep.data.count == 2)

        let fetchConfig = FetchRequest<String>.Configuration(entityName: "Item")
        #expect(fetchConfig.entityName == "Item")

        let offset = ContentOffset.zero
        #expect(offset.x == 0 && offset.y == 0)

        let detentContext = PresentationDetent.Context(maxDetentValue: 600)
        #expect(detentContext.maxDetentValue == 600)
    }

    @Test("Test CurrentValueLabel, Description, Direction, and Element")
    func testRemainingBatch60Types() {
        let label = CurrentValueLabel(title: "50%")
        #expect(type(of: label.body) != nil)

        let desc = Description(text: "Description Text")
        #expect(desc.text == "Description Text")

        let direction = Direction.forward
        #expect(direction == .forward)

        let element = Element(identifier: "elem-1")
        #expect(element.identifier == "elem-1")
    }
}
