import Foundation
import struct AtomicGraphics.CGRect
import class AtomicKit.NSWindow
import class AtomicKit.NSPanel
@_spi(Host) import AtomicCore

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

/// The menu of the title of a window (`SwiftUI.ToolbarTitleMenu`). The titles of the windows of a Mac have none.
public struct ToolbarTitleMenu<Content: View>: ToolbarContent, CustomizableToolbarContent {
    nonisolated(unsafe) let content: Content

    nonisolated public init() where Content == EmptyView { content = EmptyView() }
    nonisolated public init(@ViewBuilder content: () -> Content) { self.content = content() }

    public var body: Never { fatalError() }
    nonisolated public func _entries() -> [_ToolbarEntry]? { [] }
    nonisolated public func _entriesView() -> AnyView { AnyView(EmptyView()) }
}

extension View {
    /// Gives the title of the window a menu, which it does not show on a Mac
    /// (`SwiftUI.View.toolbarTitleMenu(content:)`).
    nonisolated public func toolbarTitleMenu<C: View>(@ViewBuilder content: () -> C) -> some View { self }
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

    #if os(macOS) || os(Windows)
    @MainActor @preconcurrency public func makeUtilityPanel() -> NSPanel {
        let hostingView = NSHostingView(inScene: content)
        let contentRect = AtomicGraphics.CGRect(x: 200, y: 200, width: 320, height: 420)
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
        hostingView.frame = AtomicGraphics.CGRect(origin: .zero, size: contentRect.size).platformValue
        panel.setNativeContentView(hostingView)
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
    #endif
}

/// A view arranging children vertically with split dividers (`SwiftUI.VSplitView`).
public struct VSplitView<Content: View>: View {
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
#if os(macOS) || os(Windows)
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

    #if os(macOS) || os(Windows)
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
    #endif
}

/// A gesture for moving or dragging a window (`SwiftUI.WindowDragGesture`).
public struct WindowDragGesture: Gesture {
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
