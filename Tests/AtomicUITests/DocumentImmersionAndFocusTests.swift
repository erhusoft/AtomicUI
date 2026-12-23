import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Document Immersion and Focus Tests")
@MainActor
struct DocumentImmersionAndFocusTests {

    // 1. FocusedValueKey & FocusedValues
    struct TestFocusKey: FocusedValueKey {
        typealias Value = String
    }

    @Test("FocusedValueKey and FocusedValues access")
    func focusedValueKeyBasics() {
        var values = FocusedValues()
        #expect(values[TestFocusKey.self] == nil)
        values[TestFocusKey.self] = "Focused Document Title"
        #expect(values[TestFocusKey.self] == "Focused Document Title")
    }

    // 2. ImmersionStyle variants
    @Test("ImmersionStyle protocols and styles")
    func immersionStyleBasics() {
        let automatic = AutomaticImmersionStyle()
        let mixed = MixedImmersionStyle()
        let full = FullImmersionStyle()
        let progressive = ProgressiveImmersionStyle()

        #expect(type(of: automatic) == AutomaticImmersionStyle.self)
        #expect(type(of: mixed) == MixedImmersionStyle.self)
        #expect(type(of: full) == FullImmersionStyle.self)
        #expect(type(of: progressive) == ProgressiveImmersionStyle.self)
    }

    // 3. ImmersiveSpace Scene and Actions
    @Test("ImmersiveSpace Scene and Actions")
    @MainActor
    func immersiveSpaceBasics() {
        let space = ImmersiveSpace(id: "space1") {
            Text("In Immersive Space")
        }
        #expect(space.id == "space1")

        let openAction = OpenImmersiveSpaceAction()
        let dismissAction = DismissImmersiveSpaceAction()
        #expect(type(of: openAction) == OpenImmersiveSpaceAction.self)
        #expect(type(of: dismissAction) == DismissImmersiveSpaceAction.self)
    }

    // 4. FileDocument Configuration and DocumentGroup Scene
    @Test("DocumentGroup scene and configurations")
    @MainActor
    func documentGroupBasics() {
        let newAction = NewDocumentAction()
        let openDocAction = OpenDocumentAction()
        #expect(type(of: newAction) == NewDocumentAction.self)
        #expect(type(of: openDocAction) == OpenDocumentAction.self)

        let button = NewDocumentButton("Create File")
        #expect(type(of: button.body) == Button<Text>.self)
    }
}
