import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI

@Suite("Section Index, SceneStorage, and Tab Customization Batch 63 Tests")
@MainActor
struct SectionIndexAndSceneStorageExtensionsTests {

    @Test("Test SceneStorageTransformBox")
    func testSceneStorageTransformBox() {
        let box = SceneStorageTransformBox()
        #expect(box.id != nil)
    }

    @Test("Test TabViewCustomization SectionCustomization Subscript")
    func testTabViewCustomization() {
        var custom = TabViewCustomization()
        let section = custom[section: "main-section"]
        #expect(section.tabOrder == nil)
        custom.resetSectionOrder(for: "main-section")
        #expect(custom[sectionID: "main-section"] == nil)
    }

    @Test("Test SectionIndexLabel and Trait Keys")
    func testSectionIndexTypes() {
        let textLabel = SectionIndexLabel.text("A")
        let imgLabel = SectionIndexLabel.image("star")
        #expect(textLabel != imgLabel)

        #expect(SectionIndexLabelKey.defaultValue == nil)
        #expect(SectionIndexTitleKey.defaultValue == nil)
    }

    @Test("Test SpatialEventCollection Event Phase")
    func testSpatialEventPhase() {
        let began = SpatialEventCollection.Event.Phase.began
        let ended = SpatialEventCollection.Event.Phase.ended
        #expect(began != ended)
    }

    @Test("Test Preview Traits and View Modifiers")
    func testPreviewTraits() {
        #expect(OnMoveTraitKey.defaultValue == nil)
        #expect(PreviewContextTraitKey.defaultValue == nil)
        #expect(PreviewDeviceTraitKey.defaultValue == nil)
        #expect(PreviewDisplayNameTraitKey.defaultValue == nil)
        #expect(PreviewInterfaceOrientationTraitKey.defaultValue == nil)
        #expect(PreviewLayoutTraitKey.defaultValue == nil)
        #expect(ShouldExpandAllTraitKey.defaultValue == false)

        let view = Text("Preview Test").previewDisplayName("Component")
        _ = type(of: view)
    }
}
