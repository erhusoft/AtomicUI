import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Toolbar Content and Interaction Tests")
@MainActor
struct ToolbarContentAndInteractionTests {

    // 1. ToolbarContent Protocol & ToolbarContentBuilder
    struct CustomToolbar: ToolbarContent {
        @State private var count = 0

        var body: some ToolbarContent {
            ToolbarItem(placement: .primaryAction) {
                Button("Done") {}
            }
            ToolbarItem(placement: .cancellationAction) {
                Button("Cancel") {}
            }
        }
    }

    @Test("Custom ToolbarContent with ToolbarContentBuilder")
    func customToolbarContentBasics() {
        let toolbar = CustomToolbar()
        #expect(toolbar._entries() == nil)
        #expect(toolbar.body._entries()?.map(\.placement) == [.primaryAction, .cancellationAction])
    }

    // 2. CustomizableToolbarContent
    struct MyCustomizableToolbar: CustomizableToolbarContent {
        var body: some CustomizableToolbarContent {
            ToolbarItem(id: "item1", placement: .primaryAction) {
                Button("Action") {}
            }
        }
    }

    @Test("CustomizableToolbarContent protocol conformance")
    func customizableToolbarContentBasics() {
        let toolbar = MyCustomizableToolbar()
        #expect(toolbar.body._entries()?.map(\.id) == ["item1"])
    }

    // 3. ToolbarRole, ToolbarPlacement, ToolbarTitleDisplayMode
    @Test("Toolbar modifiers and configuration structs")
    func toolbarConfigurationStructs() {
        let automaticRole = ToolbarRole.automatic
        let navigationRole = ToolbarRole.navigationStack
        let editorRole = ToolbarRole.editor
        #expect(automaticRole != navigationRole)
        #expect(navigationRole != editorRole)

        let automaticMode = ToolbarTitleDisplayMode.automatic
        let inlineMode = ToolbarTitleDisplayMode.inline
        let largeMode = ToolbarTitleDisplayMode.large
        #expect(automaticMode != inlineMode)
        #expect(inlineMode != largeMode)

        let automaticPlacement = ToolbarPlacement.automatic
        let bottomBarPlacement = ToolbarPlacement.bottomBar
        #expect(automaticPlacement != bottomBarPlacement)
    }

    // 4. WindowToolbarStyle and Variants
    @Test("WindowToolbarStyle conformance and implementations")
    func windowToolbarStyleVariants() {
        let defaultStyle = DefaultWindowToolbarStyle()
        let unifiedStyle = UnifiedWindowToolbarStyle()
        let compactStyle = UnifiedCompactWindowToolbarStyle()
        let expandedStyle = ExpandedWindowToolbarStyle()

        #expect(type(of: defaultStyle) == DefaultWindowToolbarStyle.self)
        #expect(type(of: unifiedStyle) == UnifiedWindowToolbarStyle.self)
        #expect(type(of: compactStyle) == UnifiedCompactWindowToolbarStyle.self)
        #expect(type(of: expandedStyle) == ExpandedWindowToolbarStyle.self)
    }

    // 5. DropProposal, DropInfo & DropDelegate
    final class MockDropDelegate: DropDelegate {
        var entered = false
        var exited = false
        var dropped = false

        func dropEntered(info: DropInfo) {
            entered = true
        }

        func dropExited(info: DropInfo) {
            exited = true
        }

        func dropUpdated(info: DropInfo) -> DropProposal? {
            return DropProposal(operation: .copy)
        }

        func performDrop(info: DropInfo) -> Bool {
            dropped = true
            return true
        }
    }

    @Test("DropDelegate lifecycle and DropProposal")
    func dropDelegateLifecycle() {
        let delegate = MockDropDelegate()
        let proposal = DropProposal(operation: .copy)
        #expect(proposal.operation == .copy)

        let info = DropInfo(location: CGPoint(x: 50, y: 100))
        #expect(info.location.x == 50)
        #expect(info.location.y == 100)

        delegate.dropEntered(info: info)
        #expect(delegate.entered)

        let updatedProposal = delegate.dropUpdated(info: info)
        #expect(updatedProposal?.operation == .copy)

        let performed = delegate.performDrop(info: info)
        #expect(performed)
        #expect(delegate.dropped)

        delegate.dropExited(info: info)
        #expect(delegate.exited)
    }

    // 6. AnimatableModifier
    struct OpacityModifier: _RemoveGlobalActorIsolation, AnimatableModifier {
        var opacity: Double

        var animatableData: Double {
            get { opacity }
            set { opacity = newValue }
        }

        func body(content: Content) -> some View {
            content.opacity(opacity)
        }
    }

    @Test("AnimatableModifier protocol and animation updates")
    func animatableModifierBasics() {
        var mod = OpacityModifier(opacity: 0.25)
        #expect(mod.animatableData == 0.25)
        mod.animatableData = 0.75
        #expect(mod.opacity == 0.75)

        let view = Text("Hello").modifier(mod)
        #expect(view != nil)
    }
}
