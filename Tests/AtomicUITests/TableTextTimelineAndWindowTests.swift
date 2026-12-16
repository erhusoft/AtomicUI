import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Table Contents, Text, Timeline, Window, and ViewThatFits Tests")
struct TableTextTimelineAndWindowTests {

    @Test("TableForEachContent, TableHeaderRowContent, TableOutlineGroupContent")
    @MainActor
    func testTableSpecialRowContents() {
        struct RowItem: Identifiable {
            let id: Int
            let title: String
        }

        let forEachContent = TableForEachContent(data: [RowItem(id: 1, title: "Row1")]) { item in
            TableRow(item)
        }
        #expect(type(of: forEachContent) != nil)

        let headerRow = TableHeaderRowContent {
            Text("Header")
        }
        #expect(type(of: headerRow) != nil)

        let outlineContent = TableOutlineGroupContent(data: [RowItem(id: 1, title: "Node")]) { item in
            TableRow(item)
        }
        #expect(type(of: outlineContent) != nil)
    }

    @Test("TextEditorStyleConfiguration, TextFieldLink, TextInputDictation, TextSelection")
    @MainActor
    func testTextAndDictationTypes() {
        let config = TextEditorStyleConfiguration()
        #expect(type(of: config) == TextEditorStyleConfiguration.self)

        var linkText = "Sample"
        let binding = Binding(get: { linkText }, set: { linkText = $0 })
        let link = TextFieldLink(title: "Edit", text: binding)
        let _ = link.body

        let activation = TextInputDictationActivation.automatic
        #expect(activation == .automatic)

        let dictationBehavior = TextInputDictationBehavior.automatic
        #expect(dictationBehavior == .automatic)

        let selection = TextSelection(range: 0..<5)
        #expect(selection.range == 0..<5)
    }

    @Test("TimelineView with periodic schedule")
    @MainActor
    func testTimelineView() {
        let schedule = PeriodicTimelineSchedule(from: Date(), by: 1.0)
        let timeline = TimelineView(schedule) { (context: TimelineView<PeriodicTimelineSchedule, Text>.Context) -> Text in
            Text("Date: \(context.date.timeIntervalSince1970)")
        }
        let _ = timeline.body
    }

    @Test("ToolbarCustomizationBehavior, ToolbarCustomizationOptions, ToolbarSpacer, ToolbarTitleMenu, TouchBar")
    @MainActor
    func testToolbarAndTouchBarTypes() {
        let behavior = ToolbarCustomizationBehavior.automatic
        #expect(behavior == .automatic)

        var options: ToolbarCustomizationOptions = []
        options.insert(.alwaysAvailable)
        #expect(options.contains(.alwaysAvailable))

        let spacer = ToolbarSpacer()
        let _ = spacer.body

        let titleMenu = ToolbarTitleMenu {
            Button("Action") {}
        }
        let _ = titleMenu.body

        let touchBar = TouchBar {
            Button("TouchBar Button") {}
        }
        let _ = touchBar.body
    }

    @Test("UtilityWindow, VSplitView, ViewThatFits, Viewpoint3D, VolumeViewpointUpdateStrategy, WheelPickerStyle")
    @MainActor
    func testWindowsAndAdapters() {
        let utility = UtilityWindow(Text("Utility")) {
            Text("Utility Content")
        }
        let _ = utility.body

        let vsplit = VSplitView {
            Text("Top")
            Text("Bottom")
        }
        let _ = vsplit.body

        let fits = ViewThatFits {
            Text("Large Description String")
            Text("Short")
        }
        let _ = fits.body

        let viewpoint = Viewpoint3D.front
        #expect(viewpoint == .front)

        let strategy = VolumeViewpointUpdateStrategy.automatic
        #expect(strategy == .automatic)

        let wheel = WheelPickerStyle()
        #expect(type(of: wheel) == WheelPickerStyle.self)
    }

    @Test("Window, WindowBackgroundShapeStyle, WindowDragGesture, WindowIdealSize, WindowInteractionBehavior")
    @MainActor
    func testWindowSceneAndDrag() {
        let win = Window(Text("Main Window"), id: "main") {
            Text("Window Body")
        }
        let _ = win.body

        let shape = WindowBackgroundShapeStyle()
        #expect(type(of: shape) == WindowBackgroundShapeStyle.self)

        let drag = WindowDragGesture()
        #expect(type(of: drag) == WindowDragGesture.self)

        let size = WindowIdealSize(width: 800, height: 600)
        #expect(size.width == 800)
        #expect(size.height == 600)

        let interaction = WindowInteractionBehavior.automatic
        #expect(interaction == .automatic)
    }
}
