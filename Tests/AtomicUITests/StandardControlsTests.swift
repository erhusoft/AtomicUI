import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Standard Controls Tests: ColorPicker, ControlGroup, DisclosureGroup, and ContentUnavailableView")
@MainActor
struct StandardControlsTests {

    @Test("ColorPicker initialization and body")
    func colorPickerBasics() {
        var selectedColor = Color.red
        let picker = ColorPicker("Choose Color", selection: Binding(get: { selectedColor }, set: { selectedColor = $0 }))
        _ = type(of: picker.body)

        let pickerWithAlpha = ColorPicker("Choose with Opacity", selection: Binding(get: { selectedColor }, set: { selectedColor = $0 }), supportsOpacity: true)
        _ = type(of: pickerWithAlpha.body)
    }

    @Test("ControlGroup and ControlGroupStyles")
    func controlGroupBasics() {
        let group = ControlGroup {
            Button("Action 1") {}
            Button("Action 2") {}
        }
        _ = type(of: group.body)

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

        let labeledContent = LabeledControlGroupContent(content: Text("Content"), label: Text("Label"))
        _ = type(of: labeledContent.body)
    }

    @Test("DisclosureGroup and DisclosureGroupStyleConfiguration")
    func disclosureGroupBasics() {
        var isExpanded = false
        let disclosure = DisclosureGroup(isExpanded: Binding(get: { isExpanded }, set: { isExpanded = $0 })) {
            Text("Detail Content")
        } label: {
            Text("Options")
        }
        _ = type(of: disclosure.body)

        let config = DisclosureGroupStyleConfiguration(
            isExpanded: .constant(true),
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
        _ = type(of: view.body)

        let searchView = ContentUnavailableView.search(text: "Query")
        _ = type(of: searchView.body)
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
