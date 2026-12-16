import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI

@Suite("Internal Scroll, SplitView, Table, Toolbar, and Task Infrastructure Tests")
struct InternalScrollSplitToolbarTaskTests {

    @Test("Test _ScrollViewRoot, _ShadowView, _SizeFittingRoot, _SplitViewContainer")
    func testRootsAndContainers() {
        let scrollRoot = _ScrollViewRoot(content: Text("Scroll Content"))
        #expect(type(of: scrollRoot.body) != nil)

        let shadowView = _ShadowView(content: Text("Shadow Content"), radius: 5.0)
        #expect(shadowView.radius == 5.0)
        #expect(type(of: shadowView.body) != nil)

        let sizeFitting = _SizeFittingRoot(content: Text("Fitted Content"))
        #expect(type(of: sizeFitting.body) != nil)

        let splitContainer = _SplitViewContainer(leading: Text("Leading"), trailing: Text("Trailing"))
        #expect(type(of: splitContainer.body) != nil)
    }

    @Test("Test _SymbolEffectsRemovedModifier, _SymmetricallyScaledText, _SystemShapeStyle")
    func testTextAndSymbolStyles() {
        let removedModifier = _SymbolEffectsRemovedModifier(isEnabled: true)
        #expect(removedModifier.isEnabled == true)

        let scaledText = _SymmetricallyScaledText(text: "Scaled", scale: 1.5)
        #expect(scaledText.scale == 1.5)
        #expect(type(of: scaledText.body) != nil)

        let systemShape = _SystemShapeStyle.tint
        #expect(systemShape.isDefaultTint == true)
    }

    @Test("Test _TabContentBodyAdaptor, _TabViewValue")
    func testTabInfrastructure() {
        let tabAdaptor = _TabContentBodyAdaptor(content: Text("Tab Content"))
        #expect(type(of: tabAdaptor.body) != nil)

        let tabValue = _TabViewValue(index: 2, title: "Tab 2")
        #expect(tabValue.index == 2)
        #expect(tabValue.title == "Tab 2")
    }

    @Test("Test _TableColumnInputs, _TableColumnOutputs, _TableRowInputs, _TableRowOutputs")
    func testTableInfrastructure() {
        var colInputs = _TableColumnInputs()
        #expect(colInputs.columnIndex == 0)
        colInputs.columnIndex = 3
        #expect(colInputs.columnIndex == 3)

        var colOutputs = _TableColumnOutputs()
        #expect(colOutputs.width == nil)
        colOutputs.width = 120
        #expect(colOutputs.width == 120)

        var rowInputs = _TableRowInputs()
        #expect(rowInputs.rowIndex == 0)
        rowInputs.rowIndex = 5
        #expect(rowInputs.rowIndex == 5)

        var rowOutputs = _TableRowOutputs()
        #expect(rowOutputs.height == nil)
        rowOutputs.height = 44
        #expect(rowOutputs.height == 44)
    }

    @Test("Test _TaskModifier, _TaskValueModifier")
    func testTaskModifiers() {
        let taskMod = _TaskModifier(priority: .background) {
            // Task block
        }
        #expect(taskMod.priority == .background)

        let taskValueMod = _TaskValueModifier(value: "Value", priority: .userInitiated) { _ in
            // Task with value
        }
        #expect(taskValueMod.value == "Value")
        #expect(taskValueMod.priority == .userInitiated)
    }

    @Test("Test _TextFieldStyleLabel, _ToolbarInputs, _ToolbarItemList, _ToolbarOutputs, _TouchBarModifier")
    func testToolbarAndControlsInfrastructure() {
        let textLabel = _TextFieldStyleLabel(title: "Username")
        #expect(type(of: textLabel.body) != nil)

        var toolbarInputs = _ToolbarInputs()
        #expect(toolbarInputs.placement == .automatic)
        toolbarInputs.placement = .navigation

        let itemList = _ToolbarItemList(items: ["Save", "Cancel"])
        #expect(itemList.items.count == 2)

        var toolbarOutputs = _ToolbarOutputs()
        #expect(toolbarOutputs.itemCount == 0)
        toolbarOutputs.itemCount = 2

        let touchBarMod = _TouchBarModifier(identifier: "com.touchbar.main")
        #expect(touchBarMod.identifier == "com.touchbar.main")
    }

    @Test("Test _TypeSelectEquivalentTableRowModifier, _WKStoryboardContent, __DesignTimeSelectionIdentifier")
    func testRowAndDesignTimeInfrastructure() {
        let typeSelectMod = _TypeSelectEquivalentTableRowModifier(string: "Apple")
        #expect(typeSelectMod.string == "Apple")

        let wkContent = _WKStoryboardContent(storyboardName: "MainStoryboard")
        #expect(wkContent.storyboardName == "MainStoryboard")
        #expect(type(of: wkContent.body) != nil)

        let designTimeID = __DesignTimeSelectionIdentifier(id: "UUID-XYZ-123")
        #expect(designTimeID.id == "UUID-XYZ-123")
    }
}
