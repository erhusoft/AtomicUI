@_spi(Host) import AtomicCore

// MARK: - ToolbarRole

/// The role assigned to a toolbar (`SwiftUI.ToolbarRole`).
public struct ToolbarRole: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarRole(rawValue: "automatic")
    public static let navigationStack = ToolbarRole(rawValue: "navigationStack")
    public static let browser = ToolbarRole(rawValue: "browser")
    public static let editor = ToolbarRole(rawValue: "editor")
}

// MARK: - ToolbarTitleDisplayMode

/// The style used to display the title in a toolbar (`SwiftUI.ToolbarTitleDisplayMode`).
public struct ToolbarTitleDisplayMode: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarTitleDisplayMode(rawValue: "automatic")
    public static let inline = ToolbarTitleDisplayMode(rawValue: "inline")
    public static let inlineLarge = ToolbarTitleDisplayMode(rawValue: "inlineLarge")
    public static let large = ToolbarTitleDisplayMode(rawValue: "large")
}

// MARK: - ToolbarPlacement

/// The placement of a toolbar (`SwiftUI.ToolbarPlacement`).
public struct ToolbarPlacement: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = ToolbarPlacement(rawValue: "automatic")
    public static let bottomBar = ToolbarPlacement(rawValue: "bottomBar")
    public static let windowToolbar = ToolbarPlacement(rawValue: "windowToolbar")

    /// The bar under the toolbar with that name (`SwiftUI.ToolbarPlacement.accessoryBar(id:)`).
    public static func accessoryBar<ID: Hashable>(id: ID) -> ToolbarPlacement { ToolbarPlacement(id: String(describing: id)) }

    /// A bar of the app's own (`SwiftUI.ToolbarPlacement.init(id:)`).
    public init(id: String) {
        rawValue = "accessoryBar"
        accessoryBar = id
    }

    /// The name of the bar under the toolbar, when it is one.
    var accessoryBar: String?
}

// MARK: - WindowToolbarStyle Protocol & Implementations

/// A style that applies standard appearance and interaction behavior to window toolbars (`SwiftUI.WindowToolbarStyle`).
public protocol WindowToolbarStyle: Sendable {}

/// The default window toolbar style (`SwiftUI.DefaultWindowToolbarStyle`).
public struct DefaultWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
}

/// A window toolbar style where the toolbar and titlebar are unified (`SwiftUI.UnifiedWindowToolbarStyle`).
public struct UnifiedWindowToolbarStyle: WindowToolbarStyle {
    let showsTitle: Bool

    public init(showsTitle: Bool = true) { self.showsTitle = showsTitle }
}

/// A compact unified window toolbar style (`SwiftUI.UnifiedCompactWindowToolbarStyle`).
public struct UnifiedCompactWindowToolbarStyle: WindowToolbarStyle {
    let showsTitle: Bool

    public init(showsTitle: Bool = true) { self.showsTitle = showsTitle }
}

/// An expanded window toolbar style (`SwiftUI.ExpandedWindowToolbarStyle`).
public struct ExpandedWindowToolbarStyle: WindowToolbarStyle {
    public init() {}
}

// MARK: - ToolbarContent

/// Items of a toolbar (`SwiftUI.ToolbarContent`). Types of the app say what they are made of in `body`, and can have
/// state and read the environment as views do.
@preconcurrency @MainActor public protocol ToolbarContent {
    associatedtype Body: ToolbarContent

    @ToolbarContentBuilder @MainActor @preconcurrency var body: Self.Body { get }

    /// The items, when they are known without evaluating the body of any type of the app.
    nonisolated func _entries() -> [_ToolbarEntry]?
    /// A view without size that has the items as a preference.
    nonisolated func _entriesView() -> AnyView
}

extension ToolbarContent {
    nonisolated public func _entries() -> [_ToolbarEntry]? { nil }
    nonisolated public func _entriesView() -> AnyView { AnyView(_CustomToolbarContent(content: self)) }
}

/// Items of a toolbar the user can arrange (`SwiftUI.CustomizableToolbarContent`).
@preconcurrency public protocol CustomizableToolbarContent: ToolbarContent where Body: CustomizableToolbarContent {}

extension Never: ToolbarContent, CustomizableToolbarContent {}

/// Evaluates the body of a type of the app as that of a view, so that its state is kept.
private struct _CustomToolbarContent<Content: ToolbarContent>: _RemoveGlobalActorIsolation, View {
    nonisolated(unsafe) let content: Content

    nonisolated init(content: Content) { self.content = content }

    var body: some View { content.body._entriesView() }
}

/// Has some items as a preference.
struct _ToolbarEntriesView: _RemoveGlobalActorIsolation, View {
    nonisolated(unsafe) let entries: [_ToolbarEntry]

    nonisolated init(_ entries: [_ToolbarEntry]) { self.entries = entries }

    var body: some View { Color.clear.frame(width: 0, height: 0).preference(key: ToolbarItemsKey.self, value: entries) }
}

/// Several contents, one after another.
public struct _ToolbarTuple<each Item: ToolbarContent>: ToolbarContent {
    nonisolated(unsafe) let items: (repeat each Item)

    nonisolated init(_ items: repeat each Item) { self.items = (repeat each items) }

    public var body: Never { fatalError() }

    nonisolated public func _entries() -> [_ToolbarEntry]? {
        var all: [_ToolbarEntry] = []
        for item in repeat each items {
            guard let some = item._entries() else { return nil }
            all += some
        }
        return all
    }

    nonisolated public func _entriesView() -> AnyView {
        var views: [AnyView] = []
        for item in repeat each items { views.append(item._entriesView()) }
        return AnyView(ZStack { ForEach(views.indices, id: \.self) { [views] in views[$0] } })
    }
}

extension _ToolbarTuple: CustomizableToolbarContent where repeat each Item: CustomizableToolbarContent {}

extension Optional: ToolbarContent where Wrapped: ToolbarContent {
    public var body: Never { fatalError() }
    nonisolated public func _entries() -> [_ToolbarEntry]? { map { $0._entries() } ?? [] }
    nonisolated public func _entriesView() -> AnyView { map { $0._entriesView() } ?? AnyView(EmptyView()) }
}

extension Optional: CustomizableToolbarContent where Wrapped: CustomizableToolbarContent {}

extension _ConditionalContent: ToolbarContent where TrueContent: ToolbarContent, FalseContent: ToolbarContent {
    public var body: Never { fatalError() }

    nonisolated public func _entries() -> [_ToolbarEntry]? {
        switch storage {
        case let .trueContent(content): content._entries()
        case let .falseContent(content): content._entries()
        }
    }

    nonisolated public func _entriesView() -> AnyView {
        switch storage {
        case let .trueContent(content): AnyView(content._entriesView())
        case let .falseContent(content): AnyView(AnyView(content._entriesView()))
        }
    }
}

extension _ConditionalContent: CustomizableToolbarContent
where TrueContent: CustomizableToolbarContent, FalseContent: CustomizableToolbarContent {}

extension Group: ToolbarContent where Content: ToolbarContent {
    nonisolated public init(@ToolbarContentBuilder content: () -> Content) { self.init(_content: content()) }

    public var body: Never { fatalError() }
    nonisolated public func _entries() -> [_ToolbarEntry]? { content._entries() }
    nonisolated public func _entriesView() -> AnyView { content._entriesView() }
}

extension Group: CustomizableToolbarContent where Content: CustomizableToolbarContent {}

/// The same content with its items changed.
struct _ChangedToolbarContent<Base: ToolbarContent>: ToolbarContent {
    nonisolated(unsafe) let base: Base
    nonisolated(unsafe) let change: (inout [_ToolbarEntry]) -> Void

    nonisolated init(base: Base, change: @escaping (inout [_ToolbarEntry]) -> Void) {
        self.base = base
        self.change = change
    }

    var body: Never { fatalError() }

    nonisolated func _entries() -> [_ToolbarEntry]? {
        guard var entries = base._entries() else { return nil }
        change(&entries)
        return entries
    }

    nonisolated func _entriesView() -> AnyView {
        AnyView(base._entriesView().transformPreference(ToolbarItemsKey.self, change))
    }
}

extension _ChangedToolbarContent: CustomizableToolbarContent where Base: CustomizableToolbarContent {}

extension ToolbarContent {
    /// Takes the items out of the toolbar (`SwiftUI.ToolbarContent.hidden(_:)`).
    nonisolated public func hidden(_ hidden: Bool = true) -> some ToolbarContent {
        _ChangedToolbarContent(base: self) { if hidden { $0 = [] } }
    }

    /// Shows or hides the background the items share; the toolbars of this system have none
    /// (`SwiftUI.ToolbarContent.sharedBackgroundVisibility(_:)`).
    nonisolated public func sharedBackgroundVisibility(_ visibility: Visibility) -> some ToolbarContent {
        _ChangedToolbarContent(base: self) { _ in }
    }
}

nonisolated extension CustomizableToolbarContent {
    nonisolated public func hidden(_ hidden: Bool = true) -> some CustomizableToolbarContent {
        _ChangedToolbarContent(base: self) { if hidden { $0 = [] } }
    }

    nonisolated public func sharedBackgroundVisibility(_ visibility: Visibility) -> some CustomizableToolbarContent {
        _ChangedToolbarContent(base: self) { _ in }
    }

    /// Whether the user can take the items out of the toolbar and move them
    /// (`SwiftUI.CustomizableToolbarContent.customizationBehavior(_:)`).
    nonisolated public func customizationBehavior(_ behavior: ToolbarCustomizationBehavior) -> some CustomizableToolbarContent {
        _ChangedToolbarContent(base: self) { entries in
            for index in entries.indices { entries[index].customization = behavior }
        }
    }

    /// Whether the items are there at first (`SwiftUI.CustomizableToolbarContent.defaultCustomization(_:options:)`).
    nonisolated public func defaultCustomization(
        _ defaultVisibility: Visibility = .automatic, options: ToolbarCustomizationOptions = []
    ) -> some CustomizableToolbarContent {
        _ChangedToolbarContent(base: self) { entries in
            for index in entries.indices where defaultVisibility != .automatic {
                entries[index].isShownByDefault = defaultVisibility == .visible
            }
        }
    }
}

// MARK: - ToolbarContentBuilder

/// Makes the content of a toolbar out of several items (`SwiftUI.ToolbarContentBuilder`).
@resultBuilder
public struct ToolbarContentBuilder {
    nonisolated public static func buildExpression<Content: ToolbarContent>(_ content: Content) -> Content { content }

    nonisolated public static func buildBlock<Content: ToolbarContent>(_ content: Content) -> Content { content }

    nonisolated public static func buildBlock<each Content: ToolbarContent>(
        _ content: repeat each Content
    ) -> _ToolbarTuple<repeat each Content> {
        _ToolbarTuple(repeat each content)
    }

    nonisolated public static func buildIf<Content: ToolbarContent>(_ content: Content?) -> Content? { content }

    nonisolated public static func buildEither<First: ToolbarContent, Second: ToolbarContent>(
        first: First
    ) -> _ConditionalContent<First, Second> { _ConditionalContent(storage: .trueContent(first)) }

    nonisolated public static func buildEither<First: ToolbarContent, Second: ToolbarContent>(
        second: Second
    ) -> _ConditionalContent<First, Second> { _ConditionalContent(storage: .falseContent(second)) }

    nonisolated public static func buildLimitedAvailability(_ content: any ToolbarContent) -> LimitedAvailabilityToolbarContent {
        LimitedAvailabilityToolbarContent(content)
    }
}
