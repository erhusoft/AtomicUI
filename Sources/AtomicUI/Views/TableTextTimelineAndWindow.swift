import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#elseif canImport(AtomicGraphics)
import AtomicGraphics
#endif
#if os(macOS)
import AppKit
#endif
import AtomicCore

// MARK: - Table Row Contents
/// A table row content container produced from a for-each sequence (`SwiftUI.TableForEachContent`).
public struct TableForEachContent<Data: RandomAccessCollection, Content: TableRowContent<Data.Element>>: TableRowContent {
    public typealias Value = Data.Element

    public var data: Data
    public var content: (Data.Element) -> Content

    public init(data: Data, @TableRowBuilder<Data.Element> content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }
}

/// A row content container representing a table header row (`SwiftUI.TableHeaderRowContent`).
public struct TableHeaderRowContent<Content: View>: @unchecked Sendable {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }
}

/// An outline row content container for hierarchical tables (`SwiftUI.TableOutlineGroupContent`).
public struct TableOutlineGroupContent<Data: RandomAccessCollection, Content: TableRowContent<Data.Element>>: TableRowContent {
    public typealias Value = Data.Element

    public var data: Data
    public var content: (Data.Element) -> Content

    public init(data: Data, @TableRowBuilder<Data.Element> content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }
}

// MARK: - TextEditorStyleConfiguration and TextFieldLink
/// Properties of a text editor instance being styled (`SwiftUI.TextEditorStyleConfiguration`).
public struct TextEditorStyleConfiguration: Sendable {
    public init() {}
}

/// A control that presents a text field when activated (`SwiftUI.TextFieldLink`).
public struct TextFieldLink: View {
    public var title: Text
    public var text: Binding<String>

    public init(title: Text, text: Binding<String>) {
        self.title = title
        self.text = text
    }

    public init<S: StringProtocol>(title: S, text: Binding<String>) {
        self.title = Text(title)
        self.text = text
    }

    public var body: some View {
        HStack {
            title
        }
    }
}

// MARK: - TextInputDictationActivation, TextInputDictationBehavior, and TextSelection
/// Activation modes for text input dictation (`SwiftUI.TextInputDictationActivation`).
public struct TextInputDictationActivation: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = TextInputDictationActivation(rawValue: 0)
    public static let disabled = TextInputDictationActivation(rawValue: 1)
}

/// The behavior of text input dictation (`SwiftUI.TextInputDictationBehavior`).
public struct TextInputDictationBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = TextInputDictationBehavior(rawValue: 0)
    public static let inline = TextInputDictationBehavior(rawValue: 1)
}

/// A selection of characters in a text field or document (`SwiftUI.TextSelection`).
public struct TextSelection: Sendable, Hashable {
    public var range: Range<Int>

    public init(range: Range<Int>) {
        self.range = range
    }

    /// Indices collection within a text selection (`SwiftUI.TextSelection.Indices`).
    public struct Indices: Sendable, Hashable {
        public var start: Int
        public var end: Int

        public init(start: Int = 0, end: Int = 0) {
            self.start = start
            self.end = end
        }
    }
}

// MARK: - TimelineView
/// The context a `TimelineView` gives its content (`SwiftUI.TimelineViewDefaultContext`).
public struct TimelineViewDefaultContext: Sendable {
    public var date: Date
    public var cadence: Cadence

    public enum Cadence: Sendable, Hashable {
        case live
        case seconds
        case minutes
    }

    public init(date: Date = Date(), cadence: Cadence = .seconds) {
        self.date = date
        self.cadence = cadence
    }
}

/// A view that updates according to a timeline schedule (`SwiftUI.TimelineView`).
public struct TimelineView<Schedule: TimelineSchedule, Content: View>: View {
    /// The date and cadence handed to the content (`SwiftUI.TimelineView.Context`).
    public typealias Context = TimelineViewDefaultContext

    public var schedule: Schedule
    public var content: (Context) -> Content

    public init(_ schedule: Schedule, @ViewBuilder content: @escaping (Context) -> Content) {
        self.schedule = schedule
        self.content = content
    }

    public var body: some View {
        _TimelineRunner(schedule: schedule, content: content)
    }

    /// How often a schedule updates, judged by the gap between its next two dates.
    static func cadence(of schedule: Schedule, at date: Date) -> Context.Cadence {
        var dates = schedule.entries(from: date, mode: .normal).makeIterator()
        guard let first = dates.next(), let second = dates.next() else { return .seconds }
        let gap = second.timeIntervalSince(first)
        return gap < 1 ? (schedule is AnimationTimelineSchedule ? .live : .seconds) : gap < 60 ? .seconds : .minutes
    }
}

/// Holds the current date of a `TimelineView` and sleeps until the next one in its schedule.
private struct _TimelineRunner<Schedule: TimelineSchedule, Content: View>: View {
    let schedule: Schedule
    let content: (TimelineView<Schedule, Content>.Context) -> Content
    @State private var date = Date()

    var body: some View {
        content(TimelineView<Schedule, Content>.Context(
            date: date, cadence: TimelineView<Schedule, Content>.cadence(of: schedule, at: date)))
            .task(id: date) {
                // The first date after the current one; a schedule that has none stops here.
                guard let next = schedule.entries(from: date, mode: .normal).lazy.first(where: { $0 > date })
                else { return }
                let wait = max(0, next.timeIntervalSinceNow)
                try? await Task.sleep(nanoseconds: UInt64(wait * 1_000_000_000))
                if !Task.isCancelled { date = next }
            }
    }
}

// MARK: - Toolbar Customization, Spacers, and TouchBar
/// Behavior for toolbar item customization (`SwiftUI.ToolbarCustomizationBehavior`).
public struct ToolbarCustomizationBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarCustomizationBehavior(rawValue: 0)
    public static let disabled = ToolbarCustomizationBehavior(rawValue: 1)
}

/// Options controlling toolbar customization (`SwiftUI.ToolbarCustomizationOptions`).
public struct ToolbarCustomizationOptions: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let alwaysAvailable = ToolbarCustomizationOptions(rawValue: 1 << 0)
}

/// A spacer item placed in toolbars (`SwiftUI.ToolbarSpacer`).
public struct ToolbarSpacer: View {
    public init() {}

    public var body: some View {
        Spacer()
    }
}

/// A menu attached to the toolbar title (`SwiftUI.ToolbarTitleMenu`).
public struct ToolbarTitleMenu<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
    }
}

/// A scene or view component representing a macOS Touch Bar (`SwiftUI.TouchBar`).
public struct TouchBar<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
    }
}

// MARK: - UtilityWindow, VSplitView, ViewThatFits, Viewpoint3D, and Volume Strategy
/// A scene presenting a floating utility window (`SwiftUI.UtilityWindow`).
public struct UtilityWindow<Content: View>: Scene, _SceneInternal {
    public var title: Text
    public var id: String?
    public var content: Content

    public init(_ title: Text, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.id = id
        self.content = content()
    }

    public init<S: StringProtocol>(_ title: S, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.id = id
        self.content = content()
    }

    public var body: some Scene {
        WindowGroup(title, id: id) {
            content
        }
    }

    #if os(macOS)
    @MainActor public func makeUtilityPanel() -> NSPanel {
        let hostingView = NSHostingView(rootView: content)
        let panel = NSPanel(
            contentRect: NSRect(x: 200, y: 200, width: 320, height: 420),
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = Self.plainString(title)
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = true
        panel.isReleasedWhenClosed = false
        hostingView.frame = NSRect(x: 0, y: 0, width: 320, height: 420)
        panel.contentView = hostingView
        return panel
    }

    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let panel = makeUtilityPanel()
        panel.orderFront(nil)
        return [panel]
    }

    private static func plainString(_ text: Text) -> String {
        switch text.storage {
        case .verbatim(let value): return value
        case .combined(let lhs, let rhs): return plainString(lhs) + plainString(rhs)
        }
    }
    #elseif os(Windows)
    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        []
    }
    #endif
}

/// A view arranging children vertically with split dividers (`SwiftUI.VSplitView`).
public struct VSplitView<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Group(subviews: content) { subviews in
            VStack(spacing: 0) {
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 {
                        Divider()
                    }
                    subview
                }
            }
        }
    }
}

/// A view that adapts to available space by picking the first child that fits (`SwiftUI.ViewThatFits`).
public struct ViewThatFits<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
    }
}

/// The viewpoint for 3D content presentation (`SwiftUI.Viewpoint3D`).
public struct Viewpoint3D: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let front = Viewpoint3D(rawValue: 0)
    public static let back = Viewpoint3D(rawValue: 1)
    public static let top = Viewpoint3D(rawValue: 2)
}

/// The update strategy for viewpoint volumes (`SwiftUI.VolumeViewpointUpdateStrategy`).
public struct VolumeViewpointUpdateStrategy: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = VolumeViewpointUpdateStrategy(rawValue: 0)
}

/// A picker style that presents choices in a wheel (`SwiftUI.WheelPickerStyle`).
public struct WheelPickerStyle: PickerStyle {
    public init() {}
}

// MARK: - Window, WindowBackgroundShapeStyle, WindowDragGesture, WindowIdealSize, WindowInteractionBehavior
/// A scene that presents an individual window (`SwiftUI.Window`).
#if os(macOS)
/// Tracks single-instance windows created by `Window` scenes, keyed by scene ID or title.
@MainActor final class _SingleWindowManager {
    static let shared = _SingleWindowManager()
    private var windows: [String: NSWindow] = [:]

    func window(forKey key: String, make: () -> NSWindow) -> NSWindow {
        if let existing = windows[key] {
            return existing
        }
        let created = make()
        windows[key] = created
        return created
    }

    func reset() {
        for window in windows.values { window.close() }
        windows.removeAll()
    }
}
#endif

public struct Window<Content: View>: Scene, _SceneInternal {
    public var title: Text
    public var id: String?
    public var content: Content

    public init(_ title: Text, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.id = id
        self.content = content()
    }

    public init<S: StringProtocol>(_ title: S, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.id = id
        self.content = content()
    }

    public var body: some Scene {
        WindowGroup(title, id: id) {
            content
        }
    }

    #if os(macOS)
    @MainActor public func makeSingleWindow() -> NSWindow {
        let titleString = Self.plainString(title)
        let key = id ?? titleString
        return _SingleWindowManager.shared.window(forKey: key) {
            let window = WindowGroup(title, id: id) { content }.makeNativeWindow()
            window.isReleasedWhenClosed = false
            return window
        }
    }

    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let window = makeSingleWindow()
        window.makeKeyAndOrderFront(nil)
        return [window]
    }

    private static func plainString(_ text: Text) -> String {
        switch text.storage {
        case .verbatim(let value): return value
        case .combined(let lhs, let rhs): return plainString(lhs) + plainString(rhs)
        }
    }
    #elseif os(Windows)
    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        []
    }
    #endif
}

/// A shape style representing the window background (`SwiftUI.WindowBackgroundShapeStyle`).
public struct WindowBackgroundShapeStyle: ShapeStyle, Sendable {
    public init() {}
}

/// A gesture for moving or dragging a window (`SwiftUI.WindowDragGesture`).
public struct WindowDragGesture: Gesture {
    public typealias Value = Void

    public init() {}

    public var body: Never {
        fatalError("WindowDragGesture cannot evaluate body directly")
    }
}

/// The ideal size for a window (`SwiftUI.WindowIdealSize`).
public struct WindowIdealSize: Sendable, Hashable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

/// Interaction behavior of windows (`SwiftUI.WindowInteractionBehavior`).
public struct WindowInteractionBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = WindowInteractionBehavior(rawValue: 0)
    public static let disabled = WindowInteractionBehavior(rawValue: 1)
}
