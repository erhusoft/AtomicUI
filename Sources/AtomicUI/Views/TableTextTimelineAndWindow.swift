import Foundation
import struct AtomicGraphics.CGRect
import AtomicKit
@_spi(Host) import AtomicCore
import func AtomicGraph.compareValues

// MARK: - TextEditorStyleConfiguration and TextFieldLink
/// Properties of a text editor instance being styled (`SwiftUI.TextEditorStyleConfiguration`).
public struct TextEditorStyleConfiguration: Sendable {
    public init() {}
}

/// A control that presents a text field when activated (`SwiftUI.TextFieldLink`).
public struct TextFieldLink: _RemoveGlobalActorIsolation, View {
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

// MARK: - TimelineView
/// The context a `TimelineView` gives its content (`SwiftUI.TimelineViewDefaultContext`).
public struct TimelineViewDefaultContext: Sendable {
    /// The date of the schedule that is being shown.
    public let date: Date
    /// How much detail there is time for. It is always `live` on a Mac.
    public let cadence: Cadence

    public enum Cadence: Comparable, Hashable, Sendable {
        case live
        case seconds
        case minutes
    }

    public init(date: Date = Date(), cadence: Cadence = .live) {
        self.date = date
        self.cadence = cadence
    }
}

/// A view that updates according to a timeline schedule (`SwiftUI.TimelineView`).
///
/// It shows the last date of the schedule that has passed, or the first one when none has. As in SwiftUI, the last date
/// of a schedule only ends the one before: it is not shown unless it is the only one.
public struct TimelineView<Schedule: TimelineSchedule, Content: View>: _RemoveGlobalActorIsolation, View {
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
}

/// Goes over the dates of a schedule as they pass.
struct TimelineClock<Schedule: TimelineSchedule> {
    private var schedule: Schedule?
    private var dates: Schedule.Entries.Iterator?
    private var date: Date?
    /// When there is something to do again, if ever.
    private(set) var next: Date?
    /// The date after `next`: the last date of a schedule is not shown, as in SwiftUI, so reaching `next` changes
    /// what is shown only when there is one.
    private var afterNext: Date?

    /// When what is shown changes next, if it ever does.
    var nextChange: Date? { afterNext == nil ? nil : next }

    /// The date that is shown `now`. The dates are asked for again only when the schedule is another one.
    mutating func date(of schedule: Schedule, at now: Date) -> Date {
        if self.schedule.map({ !compareValues($0, schedule) }) ?? true {
            self.schedule = schedule
            var dates = schedule.entries(from: now, mode: .normal).makeIterator()
            next = nil
            afterNext = nil
            if let first = dates.next() {
                date = first
                next = dates.next()
                if next != nil { afterNext = dates.next() }
            }
            self.dates = dates
        }
        advance(to: now)
        let shown = date ?? now
        date = shown
        return shown
    }

    /// Goes over the dates that have passed.
    ///
    /// - Returns: Whether there is another one to show.
    @discardableResult
    mutating func advance(to now: Date) -> Bool {
        let before = date
        while let passed = next, passed <= now {
            next = afterNext
            afterNext = next == nil ? nil : dates?.next()
            if next != nil { date = passed }
            // Dates that do not go forward would never end.
            if let next, next <= passed { break }
        }
        return date != before
    }
}

/// Shows the content of a `TimelineView` for each date of its schedule, and asks the host to be worked out again at
/// the next one, as SwiftUI's does with `ViewGraph.nextUpdate.views.at(_:)`: the hosting view draws that frame at the
/// refresh of the screen, or with a timer when it is far.
private struct _TimelineRunner<Schedule: TimelineSchedule, Content: View>: _RemoveGlobalActorIsolation, View {
    let schedule: Schedule
    let content: (TimelineView<Schedule, Content>.Context) -> Content

    private final class Storage {
        var clock = TimelineClock<Schedule>()
    }

    @State private var storage = Storage()
    private var nextUpdate = NextViewUpdate()

    init(schedule: Schedule, content: @escaping (TimelineView<Schedule, Content>.Context) -> Content) {
        self.schedule = schedule
        self.content = content
    }

    var body: some View {
        // The date of the frame being made, which is shown at the next refresh of the screen.
        let date = storage.clock.date(of: schedule, at: nextUpdate.now)
        if let next = storage.clock.nextChange { nextUpdate.at(next) }
        return content(TimelineView<Schedule, Content>.Context(date: date, cadence: .live))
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

/// A space between the items of a toolbar (`SwiftUI.ToolbarSpacer`).
public struct ToolbarSpacer: ToolbarContent, CustomizableToolbarContent {
    nonisolated let sizing: SpacerSizing
    nonisolated let placement: ToolbarItemPlacement

    nonisolated public init(_ sizing: SpacerSizing = .flexible, placement: ToolbarItemPlacement = .automatic) {
        self.sizing = sizing
        self.placement = placement
    }

    public var body: Never { fatalError() }

    nonisolated public func _entries() -> [_ToolbarEntry]? {
        [_ToolbarEntry(placement: placement, view: AnyView(EmptyView()), spacer: sizing)]
    }

    nonisolated public func _entriesView() -> AnyView { AnyView(_ToolbarEntriesView(_entries() ?? [])) }
}

/// The menu of the title of a window (`SwiftUI.ToolbarTitleMenu`).
public struct ToolbarTitleMenu<Content: View>: ToolbarContent, CustomizableToolbarContent {
    nonisolated(unsafe) let content: Content

    nonisolated public init() where Content == EmptyView { content = EmptyView() }
    nonisolated public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: Never { fatalError() }
    nonisolated public func _entries() -> [_ToolbarEntry]? {
        guard Content.self != EmptyView.self else { return [] }
        let items = content
        let menu = Menu {
            items
        } label: {
            Image(systemName: "chevron.down.circle")
        }
        return [_ToolbarEntry(placement: .navigation, view: AnyView(menu))]
    }
    nonisolated public func _entriesView() -> AnyView { AnyView(_ToolbarEntriesView(_entries() ?? [])) }
}

nonisolated extension View {
    /// Gives the title of the window a menu (`SwiftUI.View.toolbarTitleMenu(content:)`).
    nonisolated public func toolbarTitleMenu<C: View>(@ViewBuilder content: () -> C) -> some View {
        toolbar { ToolbarTitleMenu(content: content) }
    }
}

/// A scene or view component representing a macOS Touch Bar (`SwiftUI.TouchBar`).
public struct TouchBar<Content: View>: _RemoveGlobalActorIsolation, View {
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

    public init(_ titleKey: LocalizedStringKey, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(Text(titleKey), id: id, content: content)
    }

    @_disfavoredOverload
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

    @MainActor @preconcurrency public func makeUtilityPanel() -> NSPanel {
        let hostingView = NSHostingView(inScene: content)
        let contentRect = NSRect(x: 200, y: 200, width: 320, height: 420)
        let panel = NSPanel(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .resizable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = Self.plainString(title)
        panel.isFloatingPanel = true
        panel.hidesOnDeactivate = true
        panel.isReleasedWhenClosed = false
        hostingView.frame = NSRect(origin: .zero, size: contentRect.size)
        panel.contentView = hostingView
        return panel
    }

    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [NSWindow] {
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
}

/// A view arranging children vertically with split dividers (`SwiftUI.VSplitView`).
public struct VSplitView<Content: View>: _RemoveGlobalActorIsolation, View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        _ResizableSplit(axis: .vertical, content: content)._expanding()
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

public struct Window<Content: View>: Scene, _SceneInternal {
    public var title: Text
    public var id: String?
    public var content: Content

    public init(_ title: Text, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.title = title
        self.id = id
        self.content = content()
    }

    public init(_ titleKey: LocalizedStringKey, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(Text(titleKey), id: id, content: content)
    }

    @_disfavoredOverload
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

    @MainActor @preconcurrency public func makeSingleWindow() -> NSWindow {
        let titleString = Self.plainString(title)
        let key = id ?? titleString
        return _SingleWindowManager.shared.window(forKey: key) {
            let window = WindowGroup(title, id: id) { content }.makeNativeWindow()
            window.isReleasedWhenClosed = false
            return window
        }
    }

    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [NSWindow] {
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
}

/// A gesture for moving or dragging a window (`SwiftUI.WindowDragGesture`).
public struct WindowDragGesture: _RemoveGlobalActorIsolation, Gesture {
    public typealias Value = Void

    public init() {}

    public var body: Never {
        fatalError("WindowDragGesture cannot evaluate body directly")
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
    public static let enabled = WindowInteractionBehavior(rawValue: 2)
}
