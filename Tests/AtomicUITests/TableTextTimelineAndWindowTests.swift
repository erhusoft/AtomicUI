import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Table Contents, Text, Timeline, Window, and ViewThatFits Tests")
@MainActor
struct TableTextTimelineAndWindowTests {

    @Test("TableForEachContent, TableHeaderRowContent, TableOutlineGroupContent")
    @MainActor
    func testTableSpecialRowContents() {
        struct RowItem: Identifiable {
            let id: Int
            let title: String
            var inside: [RowItem]?
        }

        let forEachContent = TableForEachContent([RowItem(id: 1, title: "Row1")])
        #expect(forEachContent._tableRows().map(\.id) == [AnyHashable(1)])

        let section = Section("Header") { TableRow(RowItem(id: 2, title: "Row2")) }
        #expect(section._tableRows().first?.header != nil)
        #expect(section._tableRows().first?.children?().map(\.id) == [AnyHashable(2)])

        let child = RowItem(id: 4, title: "Leaf")
        let tree = TableOutlineGroupContent([RowItem(id: 3, title: "Node", inside: [child]), child], children: \.inside)
        #expect(tree._tableRows().map { $0.children?().count } == [1, nil])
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

        let text = "Hello world"
        let range = text.startIndex..<text.index(text.startIndex, offsetBy: 5)
        let selection = TextSelection(range: range)
        #expect(selection.indices == .selection(range))
        #expect(!selection.isInsertion)
        #expect(TextSelection(insertionPoint: text.endIndex).isInsertion)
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

        #expect(ToolbarSpacer(.fixed)._entries()?.map(\.spacer) == [.fixed])

        let emptyTitleMenu = ToolbarTitleMenu()
        #expect(emptyTitleMenu._entries()?.isEmpty == true)

        let titleMenu = ToolbarTitleMenu {
            Button("Action") {}
        }
        #expect(titleMenu._entries()?.count == 1)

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
        #expect(type(of: fits).Body.self == Never.self)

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
