import Foundation
@_spi(Host) import AtomicCore
import class AtomicKit.NSWorkspace
import class AtomicKit.NSStatusBar
import class AtomicKit.NSStatusItem
import class AtomicKit.NSPopover
import class AtomicKit.NSViewController
import class AtomicKit.NSWindow
#if os(Windows)
import protocol AtomicKit.NSApplicationDelegate
#endif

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

nonisolated extension View {
    /// Presses the button in this view with the given keys.
    nonisolated public func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command)
        -> some View {
        keyboardShortcut(KeyboardShortcut(key, modifiers: modifiers))
    }

    /// Presses the button in this view with a shortcut, or with none when it is `nil`.
    nonisolated public func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> some View {
        environment(\._viewShortcut, shortcut)
            ._keyShortcut(shortcut.map { _KeyShortcut($0.key.character, modifiers: $0.modifiers) })
    }
}

private struct ViewShortcutKey: EnvironmentKey { static var defaultValue: KeyboardShortcut? { nil } }

extension EnvironmentValues {
    fileprivate var _viewShortcut: KeyboardShortcut? {
        get { self[ViewShortcutKey.self] }
        set { self[ViewShortcutKey.self] = newValue }
    }

    /// The keys that press the button the view is in (`SwiftUI.EnvironmentValues.keyboardShortcut`).
    public var keyboardShortcut: KeyboardShortcut? { _viewShortcut }
}

// MARK: - LabeledContent
/// A container that presents content alongside a label (`SwiftUI.LabeledContent`).
public struct LabeledContent<Label: View, Content: View>: _RemoveGlobalActorIsolation, View {
    public var label: Label
    public var content: Content

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    @Environment(\._labeledContentStyle) private var style
    @Environment(\._formLayout) private var form

    /// The style that draws the content it was made from, if a style made it.
    private var styleInUse: Any.Type?

    private func configuration(in style: Any.Type) -> LabeledContentStyleConfiguration {
        var configuration = LabeledContentStyleConfiguration(label: AnyView(label), content: AnyView(content))
        configuration.styleInUse = style
        return configuration
    }

    public var body: some View {
        if let style, styleInUse != type(of: style) {
            AnyView(style.makeBody(configuration: configuration(in: type(of: style))))
        } else {
            _LabeledControl(label._bodyLabel()) {
                if form == .grouped || form == .listRow {
                    content.foregroundStyle(HierarchicalShapeStyle.secondary)
                } else {
                    content
                }
            }
            ._standardSpacing(form == .none)
        }
    }
}

public extension LabeledContent where Label == Text, Content == Text {
    init<S: StringProtocol>(_ titleKey: LocalizedStringKey, value: S) {
        self.label = Text(titleKey)
        self.content = Text(value)
    }

    @_disfavoredOverload
    init<S1: StringProtocol, S2: StringProtocol>(_ title: S1, value: S2) {
        self.label = Text(title)
        self.content = Text(value)
    }

    init<F: FormatStyle>(_ titleKey: LocalizedStringKey, value: F.FormatInput, format: F)
    where F.FormatInput: Equatable, F.FormatOutput == String {
        self.label = Text(titleKey)
        self.content = Text(value, format: format)
    }

    @_disfavoredOverload
    init<S: StringProtocol, F: FormatStyle>(_ title: S, value: F.FormatInput, format: F)
    where F.FormatInput: Equatable, F.FormatOutput == String {
        self.label = Text(title)
        self.content = Text(value, format: format)
    }
}

public extension LabeledContent
where Label == LabeledContentStyleConfiguration.Label, Content == LabeledContentStyleConfiguration.Content {
    /// The content a style is given, to draw it with something around (`SwiftUI.LabeledContent.init(_:)`).
    init(_ configuration: LabeledContentStyleConfiguration) {
        self.label = configuration.label
        self.content = configuration.content
        self.styleInUse = configuration.styleInUse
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
public struct Link<Label: View>: _RemoveGlobalActorIsolation, View {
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
            // Button actions run on the main thread.
            MainActor.assumeIsolated { openURL(destination) }
        }) {
            label
        }
        .buttonStyle(.link)
        ._accessibility(.link)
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
    @MainActor @preconcurrency public static var open: (URL) -> Bool = { url in
        AtomicKit.NSWorkspace.shared.open(url)
    }
}

extension OpenURLAction {
    /// Opens a URL: with what the app gave the environment, or else with the system
    /// (`SwiftUI.OpenURLAction.callAsFunction(_:)`).
    @MainActor @preconcurrency public func callAsFunction(_ url: URL) {
        callAsFunction(url) { _ in }
    }

    /// The same, telling whether the URL was taken (`SwiftUI.OpenURLAction.callAsFunction(_:completion:)`).
    @MainActor @preconcurrency public func callAsFunction(_ url: URL, completion: @escaping (_ accepted: Bool) -> Void) {
        let result = result(of: url)
        if let url = result.urlForSystem(opening: url) {
            completion(_SystemURLOpener.open(url))
        } else {
            completion(result == .handled)
        }
    }
}

/// A button style that styles a button as a hyperlink (`SwiftUI.LinkButtonStyle`): the label in the system link color,
/// dimmed while pressed.
public struct LinkButtonStyle: _SystemButtonStyle {
    public init() {}

    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        _LinkLabel(configuration: configuration)
    }
}

private struct _LinkLabel: _RemoveGlobalActorIsolation, View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let linkColor = colorScheme == .dark
            ? Color(red: 65.0 / 255.0, green: 156.0 / 255.0, blue: 1.0)
            : Color(red: 0.0, green: 104.0 / 255.0, blue: 218.0 / 255.0)
        _DimmingLabel(content: configuration.label.multilineTextAlignment(.center)._standardSpacing().foregroundColor(linkColor),
                      opacity: configuration.isPressed ? 0.6 : 1)
    }
}

nonisolated public extension PrimitiveButtonStyle where Self == LinkButtonStyle {
    static var link: LinkButtonStyle { LinkButtonStyle() }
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

    public static let monochrome = ListItemTint(color: .secondary)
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

// MARK: - MenuButton, MenuOrder
/// A button that displays a menu of choices (`SwiftUI.MenuButton`).
public struct MenuButton<Label: View, Content: View>: _RemoveGlobalActorIsolation, View {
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
public protocol _AppKitDelegate: NSApplicationDelegate {
    init()
}

extension _AppKitDelegate {
    public func applicationDidFinishLaunching(_ notification: Any) {}
}

// MARK: - NSApplicationDelegateAdaptor and Bridging Options
/// A property wrapper that coordinates application lifecycle events with an NSApplication delegate (`SwiftUI.NSApplicationDelegateAdaptor`).
@propertyWrapper
public struct NSApplicationDelegateAdaptor<DelegateType: AnyObject>: DynamicProperty {
    public var wrappedValue: DelegateType

    @MainActor public init(_ delegateType: DelegateType.Type = DelegateType.self) where DelegateType: _AppKitDelegate {
        self.wrappedValue = delegateType.init()
    }

    public init(_ makeDelegate: () -> DelegateType) {
        self.wrappedValue = makeDelegate()
    }
}

#if os(Windows)
extension NSApplicationDelegateAdaptor: _ApplicationDelegateProviding {
    var _applicationDelegate: AnyObject { wrappedValue }
}
#endif
#endif

/// Options controlling bridging behavior for NSHostingScene (`SwiftUI.NSHostingSceneBridgingOptions`).
public struct NSHostingSceneBridgingOptions: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The title and the subtitle of the window.
    public static let title = NSHostingSceneBridgingOptions(rawValue: 1 << 0)
    /// The items of the toolbar of the window.
    public static let toolbars = NSHostingSceneBridgingOptions(rawValue: 1 << 1)
    public static let all: NSHostingSceneBridgingOptions = [.title, .toolbars]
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
    /// The `preferredContentSize` of a view controller follows its content.
    public static let preferredContentSize = NSHostingSizingOptions(rawValue: 1 << 4)
    /// The least, the ideal and the largest size.
    public static let standardBounds: NSHostingSizingOptions = [.minSize, .intrinsicContentSize, .maxSize]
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
    /// A value, or one that was read from a saved path and is not yet known to be of any type of the app.
    private enum Element: Equatable {
        case value(AnyHashable)
        case saved(type: String, json: String)
    }

    private var elements: [Element] = []

    public init() {}

    public init<S: Sequence>(_ elements: S) where S.Element: Hashable {
        self.elements = elements.map { .value(AnyHashable($0)) }
    }

    /// The path that was saved (`SwiftUI.NavigationPath.init(_:)`).
    public init(_ codable: CodableRepresentation) {
        elements = codable.items.map { .saved(type: $0.type, json: $0.json) }
    }

    public var count: Int {
        elements.count
    }

    /// What saves the path, or `nil` when one of its values cannot be saved (`SwiftUI.NavigationPath.codable`).
    public var codable: CodableRepresentation? {
        var items: [CodableRepresentation.Item] = []
        for element in elements {
            switch element {
            case let .saved(type, json): items.append(.init(type: type, json: json))
            case let .value(value):
                guard let base = value.base as? any (Codable & Hashable), let data = try? JSONEncoder().encode(base),
                      let json = String(data: data, encoding: .utf8) else { return nil }
                items.append(.init(type: Self.name(of: Swift.type(of: base)), json: json))
            }
        }
        return CodableRepresentation(items: items)
    }

    /// The name a type is saved under, with that of its module.
    static func name(of type: Any.Type) -> String { _typeName(type, qualified: true) }

    /// A path as it is saved: the types and the values, from the last one to the first
    /// (`SwiftUI.NavigationPath.CodableRepresentation`).
    public struct CodableRepresentation: Codable, Equatable, Sendable {
        struct Item: Equatable, Sendable {
            let type: String
            let json: String
        }

        let items: [Item]

        init(items: [Item]) { self.items = items }

        public init(from decoder: any Decoder) throws {
            var container = try decoder.unkeyedContainer()
            var items: [Item] = []
            while !container.isAtEnd {
                let type = try container.decode(String.self)
                items.append(Item(type: type, json: try container.decode(String.self)))
            }
            self.items = items.reversed()
        }

        public func encode(to encoder: any Encoder) throws {
            var container = encoder.unkeyedContainer()
            for item in items.reversed() {
                try container.encode(item.type)
                try container.encode(item.json)
            }
        }
    }

    /// The value of a saved path whose type the stack does not know yet.
    struct Unknown: Hashable {
        let type: String
        let json: String
    }

    /// The values, for the stack that shows them. The ones of a saved path are read with the types that have a
    /// destination, given by their names.
    func values(of types: [String: Any.Type] = [:]) -> [AnyHashable] {
        elements.map { element in
            switch element {
            case let .value(value): return value
            case let .saved(name, json):
                func read<V: Decodable & Hashable>(_ type: V.Type) -> AnyHashable? {
                    (try? JSONDecoder().decode(V.self, from: Data(json.utf8))).map { AnyHashable($0) }
                }
                if let type = types[name] as? any (Decodable & Hashable).Type, let value = read(type) { return value }
                return AnyHashable(Unknown(type: name, json: json))
            }
        }
    }

    mutating func append(anyValue value: AnyHashable) {
        elements.append(.value(value))
    }

    public var isEmpty: Bool {
        elements.isEmpty
    }

    public mutating func append<V: Hashable>(_ value: V) {
        elements.append(.value(AnyHashable(value)))
    }

    public mutating func removeLast(_ k: Int = 1) {
        elements.removeLast(k)
    }
}

/// A view for presenting a stack of views in a navigation interface (`SwiftUI.NavigationView`).
public struct NavigationView<Content: View>: _RemoveGlobalActorIsolation, View {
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

