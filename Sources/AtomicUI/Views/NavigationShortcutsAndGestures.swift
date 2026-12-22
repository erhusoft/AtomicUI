import Foundation
import AtomicCore
import class AtomicKit.NSWorkspace
import class AtomicKit.NSStatusBar
import class AtomicKit.NSStatusItem
import class AtomicKit.NSPopover
import class AtomicKit.NSViewController
import class AtomicKit.NSWindow

// MARK: - KeyPress and KeyboardShortcut
/// A key pressed, held or released while a view inside the one that hears it has the keyboard (`SwiftUI.KeyPress`).
public struct KeyPress: Sendable, Hashable {
    /// The moments of a key press that a view can hear (`SwiftUI.KeyPress.Phases`).
    public struct Phases: OptionSet, Sendable, Hashable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public static let down = Phases(rawValue: 1 << 0)
        public static let `repeat` = Phases(rawValue: 1 << 1)
        public static let up = Phases(rawValue: 1 << 2)
        public static let all: Phases = [.down, .repeat, .up]
    }

    /// Whether the view took the key, or lets the views around it hear it (`SwiftUI.KeyPress.Result`).
    public enum Result: Sendable, Hashable {
        case handled
        case ignored
    }

    public var phase: Phases
    /// The key, as on a keyboard without modifiers.
    public var key: KeyEquivalent
    /// What the key types with the modifiers held.
    public var characters: String
    public var modifiers: EventModifiers

    public init(phase: Phases, key: KeyEquivalent, characters: String, modifiers: EventModifiers) {
        self.phase = phase
        self.key = key
        self.characters = characters
        self.modifiers = modifiers
    }
}

/// A combination of key and modifier keys that activates a button or command (`SwiftUI.KeyboardShortcut`).
public struct KeyboardShortcut: Sendable, Hashable {
    public var key: KeyEquivalent
    public var modifiers: EventModifiers

    public init(_ key: KeyEquivalent, modifiers: EventModifiers = .command) {
        self.key = key
        self.modifiers = modifiers
    }

    public static let defaultAction = KeyboardShortcut(.return, modifiers: [])
    public static let cancelAction = KeyboardShortcut(.escape, modifiers: [])
}

extension View {
    /// Presses the button in this view with the given keys.
    nonisolated public func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command)
        -> some View {
        _keyShortcut(_KeyShortcut(key.character, modifiers: modifiers))
    }

    /// Presses the button in this view with a shortcut, or with none when it is `nil`.
    nonisolated public func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> some View {
        _keyShortcut(shortcut.map { _KeyShortcut($0.key.character, modifiers: $0.modifiers) })
    }
}

// MARK: - LabeledContent and LabeledToolbarItemGroupContent
/// A container that presents content alongside a label (`SwiftUI.LabeledContent`).
public struct LabeledContent<Label: View, Content: View>: View {
    public var label: Label
    public var content: Content

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    public var body: some View {
        HStack(spacing: 8) {
            label
            content
        }
    }
}

public extension LabeledContent where Label == Text, Content == Text {
    init(_ titleKey: String, value: String) {
        self.label = Text(titleKey)
        self.content = Text(value)
    }
}

public extension LabeledContent where Label == Text {
    init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.label = Text(titleKey)
        self.content = content()
    }

    init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.label = Text(title)
        self.content = content()
    }
}

/// Content for a labeled toolbar item group (`SwiftUI.LabeledToolbarItemGroupContent`).
public struct LabeledToolbarItemGroupContent: @unchecked Sendable {
    public var label: AnyView
    public var content: AnyView

    public init(label: AnyView, content: AnyView) {
        self.label = label
        self.content = content
    }
}

// MARK: - LiftHoverEffect and LimitedAvailabilityConfiguration
/// A hover effect that elevates the hovered view (`SwiftUI.LiftHoverEffect`).
public struct LiftHoverEffect: Sendable, Hashable {
    public init() {}
}

/// A configuration object for limited availability components (`SwiftUI.LimitedAvailabilityConfiguration`).
public struct LimitedAvailabilityConfiguration: Sendable, Hashable {
    public init() {}
}

// MARK: - Link, LinkButtonStyle, and LinkShapeStyle
/// A control for navigating to a URL (`SwiftUI.Link`).
///
/// A click hands the destination to the `openURL` action of the environment. When the action answers
/// `.systemAction`, the system opens the URL (or the one the answer names) in the default app.
public struct Link<Label: View>: View {
    @Environment(\.openURL) private var openURL: OpenURLAction
    public var destination: URL
    public var label: Label

    public init(destination: URL, @ViewBuilder label: () -> Label) {
        self.destination = destination
        self.label = label()
    }

    public var body: some View {
        let openURL = openURL
        let destination = destination
        return Button(action: {
            if let url = openURL(destination).urlForSystem(opening: destination) {
                // Button actions run on the main thread.
                MainActor.assumeIsolated { _SystemURLOpener.open(url) }
            }
        }) {
            label
        }
        .buttonStyle(.link)
        ._pointerCursor(.pointingHand)
    }
}

public extension Link where Label == Text {
    init(_ titleKey: LocalizedStringKey, destination: URL) {
        self.destination = destination
        self.label = Text(titleKey)
    }

    init<S: StringProtocol>(_ title: S, destination: URL) {
        self.destination = destination
        self.label = Text(title)
    }
}

/// Opens URLs in their default app. Tests replace it.
public enum _SystemURLOpener {
    @MainActor public static var open: (URL) -> Void = { url in
        AtomicKit.NSWorkspace.shared.open(url)
    }
}

/// A button style that styles a button as a hyperlink (`SwiftUI.LinkButtonStyle`): the label in the system link color,
/// dimmed while pressed.
public struct LinkButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        _LinkLabel(configuration: configuration)
    }
}

private struct _LinkLabel: View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let linkColor = colorScheme == .dark
            ? Color(red: 65.0 / 255.0, green: 156.0 / 255.0, blue: 1.0)
            : Color(red: 0.0, green: 104.0 / 255.0, blue: 218.0 / 255.0)
        configuration.label
            .foregroundColor(linkColor)
            .opacity(configuration.isPressed ? 0.6 : 1.0)
    }
}

public extension ButtonStyle where Self == LinkButtonStyle {
    static var link: LinkButtonStyle { LinkButtonStyle() }
}

/// A shape style representing the link color (`SwiftUI.LinkShapeStyle`).
public struct LinkShapeStyle: ShapeStyle, Sendable {
    public init() {}
}

// MARK: - ListItemTint and ListSectionSpacing
/// The tint applied to items within a list (`SwiftUI.ListItemTint`).
public struct ListItemTint: Sendable, Hashable {
    public var color: Color?

    private init(color: Color?) {
        self.color = color
    }

    public static func fixed(_ color: Color) -> ListItemTint {
        ListItemTint(color: color)
    }

    public static func preferred(_ color: Color) -> ListItemTint {
        ListItemTint(color: color)
    }

    public static let monochrome = ListItemTint(color: nil)
}

/// The spacing applied between sections in a list (`SwiftUI.ListSectionSpacing`).
public struct ListSectionSpacing: Sendable, Hashable {
    public var value: Double?

    private init(value: Double?) {
        self.value = value
    }

    public static let `default` = ListSectionSpacing(value: nil)
    public static let compact = ListSectionSpacing(value: 8)

    public static func custom(_ value: Double) -> ListSectionSpacing {
        ListSectionSpacing(value: value)
    }
}

// MARK: - MagnificationGesture and MagnifyGesture
/// A gesture that recognizes pinch-to-zoom magnification (`SwiftUI.MagnificationGesture`).
public struct MagnificationGesture: _TrackpadGestureProviding {
    public typealias Value = Double

    public var minimumScaleDelta: Double

    public init(minimumScaleDelta: Double = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }

    public func _trackpad(changed: @escaping (Value) -> Void, ended: @escaping (Value) -> Void) -> _TrackpadSettings? {
        _TrackpadSettings(kind: .magnification, minimumDelta: minimumScaleDelta,
                         changed: changed, ended: ended)
    }

    public var body: Never {
        fatalError("MagnificationGesture cannot evaluate body directly")
    }
}

/// A gesture that recognizes magnification events (`SwiftUI.MagnifyGesture`).
public struct MagnifyGesture: _TrackpadGestureProviding {
    public typealias Value = Double

    public var minimumScaleDelta: Double

    public init(minimumScaleDelta: Double = 0.01) {
        self.minimumScaleDelta = minimumScaleDelta
    }

    public func _trackpad(changed: @escaping (Value) -> Void, ended: @escaping (Value) -> Void) -> _TrackpadSettings? {
        _TrackpadSettings(kind: .magnification, minimumDelta: minimumScaleDelta,
                         changed: changed, ended: ended)
    }

    public var body: Never {
        fatalError("MagnifyGesture cannot evaluate body directly")
    }
}

// MARK: - MenuBarExtra, MenuButton, MenuOrder
#if os(macOS)
/// Hosts a `MenuBarExtra` via `AtomicKit.NSStatusItem` with a transient `AtomicKit.NSPopover`.
@MainActor final class _MenuBarExtraController {
    static var activeControllers: [_MenuBarExtraController] = []

    let statusItem: AtomicKit.NSStatusItem
    let popover: AtomicKit.NSPopover

    init<Content: View>(title: String, systemImage: String?, content: Content) {
        self.statusItem = AtomicKit.NSStatusBar.system.statusItem(withLength: AtomicKit.NSStatusItem.variableLength)
        self.popover = AtomicKit.NSPopover()

        statusItem.configureButton(title: title, systemImage: systemImage)
        statusItem.onAction = { [weak self] in
            self?.togglePopover(nil)
        }

        let controller = AtomicKit.NSViewController()
        let hosting = NSHostingView(rootView: content)
        let fitting = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: nil, height: nil))
        let width = max(180.0, ceil(fitting.width))
        let height = max(80.0, ceil(fitting.height))
        hosting.frame.origin = .zero
        hosting.frame.size.width = width
        hosting.frame.size.height = height
        popover.contentSize.width = width
        popover.contentSize.height = height
        popover.behavior = .transient
        popover.contentViewController = controller
        popover.contentView = hosting
    }

    func togglePopover(_ sender: Any?) {
        if popover.isShown {
            popover.performClose(sender)
        } else {
            popover.show(relativeTo: statusItem, preferredEdge: .minY)
        }
    }

    func remove() {
        popover.close()
        AtomicKit.NSStatusBar.system.removeStatusItem(statusItem)
        Self.activeControllers.removeAll { $0 === self }
    }
}
#endif

/// An entry in the system menu bar (`SwiftUI.MenuBarExtra`).
public struct MenuBarExtra<Content: View, Label: View>: Scene, _SceneInternal {
    public var title: String
    public var systemImage: String?
    public var content: Content
    public var label: Label

    public init(_ title: String, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.title = title
        self.systemImage = nil
        self.content = content()
        self.label = label()
    }

    public init(_ title: String, systemImage: String, @ViewBuilder content: () -> Content) where Label == Image {
        self.title = title
        self.systemImage = systemImage
        self.content = content()
        self.label = Image(systemName: systemImage)
    }

    public var body: some Scene {
        WindowGroup(title) {
            content
        }
    }

    #if os(macOS)
    @MainActor func makeStatusBarController() -> _MenuBarExtraController {
        _MenuBarExtraController(title: title, systemImage: systemImage, content: content)
    }

    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let controller = makeStatusBarController()
        _MenuBarExtraController.activeControllers.append(controller)
        return []
    }
    #elseif os(Windows)
    @MainActor public func _makeAndPresentNativeWindows() -> [NSWindow] {
        []
    }
    #endif
}

/// A button that displays a menu of choices (`SwiftUI.MenuButton`).
public struct MenuButton<Label: View, Content: View>: View {
    public var label: Label
    public var content: Content

    public init(label: Label, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    public var body: some View {
        Menu(content: { content }, label: { label })
    }
}

/// The order of items in a menu (`SwiftUI.MenuOrder`).
public enum MenuOrder: Sendable, Hashable {
    case automatic
    case fixed
    case priority
}

#if canImport(Darwin)
// MARK: - NSApplicationDelegateAdaptor and Bridging Options
/// A property wrapper that coordinates application lifecycle events with an NSApplication delegate (`SwiftUI.NSApplicationDelegateAdaptor`).
@propertyWrapper
public struct NSApplicationDelegateAdaptor<DelegateType: NSObject>: DynamicProperty {
    public var wrappedValue: DelegateType

    public init(_ delegateType: DelegateType.Type = DelegateType.self) {
        self.wrappedValue = delegateType.init()
    }

    public init(_ makeDelegate: () -> DelegateType) {
        self.wrappedValue = makeDelegate()
    }
}

extension NSApplicationDelegateAdaptor: _ApplicationDelegateProviding {
    var _applicationDelegate: NSObject { wrappedValue }
}
#else
public protocol _AppKitDelegate: AnyObject {
    init()
}

// MARK: - NSApplicationDelegateAdaptor and Bridging Options
/// A property wrapper that coordinates application lifecycle events with an NSApplication delegate (`SwiftUI.NSApplicationDelegateAdaptor`).
@propertyWrapper
public struct NSApplicationDelegateAdaptor<DelegateType: AnyObject>: DynamicProperty {
    public var wrappedValue: DelegateType

    public init(_ delegateType: DelegateType.Type = DelegateType.self) where DelegateType: _AppKitDelegate {
        self.wrappedValue = delegateType.init()
    }

    public init(_ makeDelegate: () -> DelegateType) {
        self.wrappedValue = makeDelegate()
    }
}
#endif

/// Options controlling bridging behavior for NSHostingScene (`SwiftUI.NSHostingSceneBridgingOptions`).
public struct NSHostingSceneBridgingOptions: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let sceneHierarchy = NSHostingSceneBridgingOptions(rawValue: 1 << 0)
}

/// Options for sizing NSHostingView or NSHostingController (`SwiftUI.NSHostingSizingOptions`).
public struct NSHostingSizingOptions: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let minSize = NSHostingSizingOptions(rawValue: 1 << 0)
    public static let intrinsicContentSize = NSHostingSizingOptions(rawValue: 1 << 1)
    public static let maxSize = NSHostingSizingOptions(rawValue: 1 << 2)
}

// MARK: - NavigationBarItem and NavigationLinkPickerStyle
/// An item placed on the navigation bar (`SwiftUI.NavigationBarItem`).
public struct NavigationBarItem: Sendable {
    public var title: String

    public init(title: String = "") {
        self.title = title
    }
}

/// A picker style that presents choices via a navigation link (`SwiftUI.NavigationLinkPickerStyle`).
public struct NavigationLinkPickerStyle: PickerStyle {
    public init() {}
}

// MARK: - NavigationPath, NavigationView, NavigationSplitViewColumn, OnInsertTableRowModifier
/// A type-erased list of data representing the content of a navigation stack (`SwiftUI.NavigationPath`).
public struct NavigationPath: Equatable, @unchecked Sendable {
    private var elements: [AnyHashable] = []

    public init() {}

    public init<S: Sequence>(_ elements: S) where S.Element: Hashable {
        self.elements = elements.map { AnyHashable($0) }
    }

    public var count: Int {
        elements.count
    }

    /// The values, for the stack that shows them.
    var values: [AnyHashable] { elements }

    mutating func append(anyValue value: AnyHashable) {
        elements.append(value)
    }

    public var isEmpty: Bool {
        elements.isEmpty
    }

    public mutating func append<V: Hashable>(_ value: V) {
        elements.append(AnyHashable(value))
    }

    public mutating func removeLast(_ k: Int = 1) {
        elements.removeLast(k)
    }

    public static func == (lhs: NavigationPath, rhs: NavigationPath) -> Bool {
        lhs.elements == rhs.elements
    }
}

/// A view for presenting a stack of views in a navigation interface (`SwiftUI.NavigationView`).
public struct NavigationView<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        NavigationStack {
            content
        }
    }
}

/// The column identifiers for a navigation split view (`SwiftUI.NavigationSplitViewColumn`).
public enum NavigationSplitViewColumn: Sendable, Hashable {
    case sidebar
    case content
    case detail
}

/// A table row modifier for handling insertion of elements (`SwiftUI.OnInsertTableRowModifier`).
public struct OnInsertTableRowModifier: _TableRowContentModifier, Sendable {
    public typealias Content = TableRow<AnyIdentifiable>
    public typealias Body = TableRow<AnyIdentifiable>

    public init() {}

    public func body(content: TableRow<AnyIdentifiable>) -> TableRow<AnyIdentifiable> {
        content
    }
}
