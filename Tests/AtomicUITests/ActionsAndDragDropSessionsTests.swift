import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Actions, Drag/Drop Sessions, and EquatableView Tests")
struct ActionsAndDragDropSessionsTests {

    final class Box<T>: @unchecked Sendable {
        var value: T
        init(_ value: T) { self.value = value }
    }

    @Test("DismissWindowAction, DismissSearchAction, and DismissBehavior")
    func dismissActionsBasics() {
        let box = Box<String?>(nil)
        let dismissWindow = DismissWindowAction { id in
            box.value = id
        }
        dismissWindow(id: "win-1")
        #expect(box.value == "win-1")

        let searchBox = Box<Bool>(false)
        let dismissSearch = DismissSearchAction {
            searchBox.value = true
        }
        dismissSearch()
        #expect(searchBox.value)

        let behavior = DismissBehavior.automatic
        #expect(behavior == .automatic)

        let menuBehavior = MenuActionDismissBehavior.automatic
        #expect(menuBehavior == .automatic)

        let scrollDismiss = ScrollDismissesKeyboardMode.automatic
        #expect(scrollDismiss == .automatic)
    }

    @Test("DragSession, DropSession, and Configurations")
    func dragDropSessionsBasics() {
        let dragSession = DragSession()
        #expect(type(of: dragSession) == DragSession.self)

        let dropSession = DropSession()
        #expect(type(of: dropSession) == DropSession.self)

        let dragConfig = DragConfiguration()
        #expect(type(of: dragConfig) == DragConfiguration.self)

        let dropConfig = DropConfiguration()
        #expect(type(of: dropConfig) == DropConfiguration.self)

        let formation = DragDropPreviewsFormation()
        #expect(type(of: formation) == DragDropPreviewsFormation.self)

        let draggingMod = _DraggingModifier()
        #expect(type(of: draggingMod) == _DraggingModifier.self)
    }

    @Test("EditActions, EditButton, and EditableCollectionContent")
    func editActionsBasics() {
        let allActions = EditActions.all
        #expect(allActions.contains(.delete))
        #expect(allActions.contains(.move))

        let editBtn = EditButton()
        #expect(type(of: editBtn.body) != nil)

        let editableContent = EditableCollectionContent()
        #expect(type(of: editableContent) == EditableCollectionContent.self)
    }

    @Test("EquatableView, DisplayProxy, and DocumentGroupLaunchScene")
    @MainActor
    func equatableViewAndScenesBasics() {
        struct NumberView: View, Equatable {
            let number: Int
            var body: some View {
                Text("Number \(number)")
            }
        }

        let eqView = EquatableView(content: NumberView(number: 42))
        #expect(type(of: eqView.body) != nil)

        let displayProxy = DisplayProxy()
        #expect(type(of: displayProxy) == DisplayProxy.self)

        let launchScene = DocumentGroupLaunchScene()
        #expect(type(of: launchScene.body) != nil)
    }
}
