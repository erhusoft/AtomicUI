import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Standard Controls Tests: ColorPicker, ControlGroup, DisclosureGroup, and ContentUnavailableView")
struct StandardControlsTests {

    @Test("ColorPicker initialization and body")
    func colorPickerBasics() {
        var selectedColor = Color.red
        let picker = ColorPicker("Choose Color", selection: Binding(get: { selectedColor }, set: { selectedColor = $0 }))
        #expect(type(of: picker.body) != nil)

        let pickerWithAlpha = ColorPicker("Choose with Opacity", selection: Binding(get: { selectedColor }, set: { selectedColor = $0 }), supportsOpacity: true)
        #expect(type(of: pickerWithAlpha.body) != nil)
    }

    @Test("ControlGroup and ControlGroupStyles")
    func controlGroupBasics() {
        let group = ControlGroup {
            Button("Action 1") {}
            Button("Action 2") {}
        }
        #expect(type(of: group.body) != nil)

        let compactStyle = CompactMenuControlGroupStyle()
        let menuStyle = MenuControlGroupStyle()
        let navStyle = NavigationControlGroupStyle()
        let paletteStyle = PaletteControlGroupStyle()

        #expect(type(of: compactStyle) == CompactMenuControlGroupStyle.self)
        #expect(type(of: menuStyle) == MenuControlGroupStyle.self)
        #expect(type(of: navStyle) == NavigationControlGroupStyle.self)
        #expect(type(of: paletteStyle) == PaletteControlGroupStyle.self)

        let config = ControlGroupStyleConfiguration(content: ControlGroupStyleConfiguration.Content(Text("Items")))
        #expect(config.content != nil)

        let labeledContent = LabeledControlGroupContent(label: Text("Label"), content: Text("Content"))
        #expect(type(of: labeledContent.body) != nil)
    }

    @Test("DisclosureGroup and DisclosureGroupStyleConfiguration")
    func disclosureGroupBasics() {
        var isExpanded = false
        let disclosure = DisclosureGroup(isExpanded: Binding(get: { isExpanded }, set: { isExpanded = $0 })) {
            Text("Detail Content")
        } label: {
            Text("Options")
        }
        #expect(type(of: disclosure.body) != nil)

        let config = DisclosureGroupStyleConfiguration(
            isExpanded: true,
            content: DisclosureGroupStyleConfiguration.Content(Text("Content")),
            label: DisclosureGroupStyleConfiguration.Label(Text("Label"))
        )
        #expect(config.isExpanded)
        #expect(type(of: config.label) == DisclosureGroupStyleConfiguration.Label.self)
        #expect(type(of: config.content) == DisclosureGroupStyleConfiguration.Content.self)
    }

    @Test("ContentUnavailableView basics")
    func contentUnavailableViewBasics() {
        let view = ContentUnavailableView("No Content", systemImage: "tray", description: Text("Please check back later"))
        #expect(type(of: view.body) != nil)

        let searchView = ContentUnavailableView.search(text: "Query")
        #expect(type(of: searchView.body) != nil)
    }

    @Test("ContextMenu and ActionSheet basics")
    func contextMenuAndActionSheetBasics() {
        let menu = ContextMenu {
            Button("Option 1") {}
            Button("Option 2") {}
        }
        #expect(type(of: menu) == ContextMenu<TupleView<(Button<Text>, Button<Text>)>>.self)

        let sheet = ActionSheet(title: Text("Confirm"), message: Text("Are you sure?"), buttons: [
            .default(Text("Yes")),
            .cancel()
        ])
        #expect(sheet.buttons.count == 2)
    }
}
