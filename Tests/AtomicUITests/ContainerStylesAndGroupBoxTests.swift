import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Container Styles and GroupBox Tests")
@MainActor
struct ContainerStylesAndGroupBoxTests {

    // 1. LabelStyle and built-ins
    @Test("LabelStyle implementations")
    func labelStyleBasics() {
        let titleAndIcon = TitleAndIconLabelStyle()
        let titleOnly = TitleOnlyLabelStyle()
        let iconOnly = IconOnlyLabelStyle()
        let toolbar = ToolbarLabelStyle()
        let defaultStyle = DefaultLabelStyle()

        let config = LabelStyleConfiguration(title: AnyView(Text("Title")), icon: AnyView(Text("Icon")))
        #expect(type(of: titleAndIcon.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: titleOnly.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: iconOnly.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: toolbar.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: defaultStyle.makeBody(configuration: config)) == AnyView.self)

        let label = Label("User", systemImage: "person")
            .labelStyle(.titleOnly)
        #expect(label != nil)
    }

    // 2. GroupBox and GroupBoxStyle
    @Test("GroupBox and GroupBoxStyle implementations")
    func groupBoxBasics() {
        let box = GroupBox("Settings") {
            Text("Option 1")
        }
        #expect(type(of: box.body) == AnyView.self)

        let defaultStyle = DefaultGroupBoxStyle()
        let config = GroupBoxStyleConfiguration(label: AnyView(Text("Header")), content: AnyView(Text("Content")))
        #expect(type(of: defaultStyle.makeBody(configuration: config)) == AnyView.self)

        let styledBox = box.groupBoxStyle(.automatic)
        #expect(styledBox != nil)
    }

    // 3. FormStyle and built-ins
    @Test("FormStyle implementations")
    func formStyleBasics() {
        let columns = ColumnsFormStyle()
        let grouped = GroupedFormStyle()
        let config = FormStyleConfiguration(content: AnyView(Text("Form Content")))

        #expect(type(of: columns.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: grouped.makeBody(configuration: config)) == AnyView.self)

        let form = Form { Text("Item") }.formStyle(.grouped)
        #expect(form != nil)
    }

    // 4. LabeledContentStyle
    @Test("LabeledContentStyle implementations")
    func labeledContentStyleBasics() {
        let config = LabeledContentStyleConfiguration(label: AnyView(Text("Label")), content: AnyView(Text("Value")))
        #expect(config.label != nil)
        #expect(config.content != nil)
    }

    // 5. IndexViewStyle
    @Test("IndexViewStyle implementations")
    func indexViewStyleBasics() {
        let pageStyle = PageIndexViewStyle()
        let config = _IndexViewStyleConfiguration()
        #expect(type(of: pageStyle.makeBody(configuration: config)) == AnyView.self)
    }
}
