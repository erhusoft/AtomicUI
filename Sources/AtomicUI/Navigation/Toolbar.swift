import AtomicCore

/// Placement options for toolbar items (`SwiftUI.ToolbarItemPlacement`).
public struct ToolbarItemPlacement: Equatable, Hashable, Sendable {
    public enum Role: Equatable, Hashable, Sendable {
        case automatic
        case primaryAction
        case cancellationAction
        case confirmationAction
        case destructiveAction
        case secondaryAction
        case principal
        case navigation
        case status
        case topBarLeading
        case topBarTrailing
        case bottomBar
        case keyboard
    }

    public let role: Role

    public init(role: Role) {
        self.role = role
    }

    public static let automatic = ToolbarItemPlacement(role: .automatic)
    public static let primaryAction = ToolbarItemPlacement(role: .primaryAction)
    public static let cancellationAction = ToolbarItemPlacement(role: .cancellationAction)
    public static let confirmationAction = ToolbarItemPlacement(role: .confirmationAction)
    public static let destructiveAction = ToolbarItemPlacement(role: .destructiveAction)
    public static let secondaryAction = ToolbarItemPlacement(role: .secondaryAction)
    public static let principal = ToolbarItemPlacement(role: .principal)
    public static let navigation = ToolbarItemPlacement(role: .navigation)
    public static let status = ToolbarItemPlacement(role: .status)
    public static let topBarLeading = ToolbarItemPlacement(role: .topBarLeading)
    public static let topBarTrailing = ToolbarItemPlacement(role: .topBarTrailing)
    public static let bottomBar = ToolbarItemPlacement(role: .bottomBar)
    public static let keyboard = ToolbarItemPlacement(role: .keyboard)
}

/// An item that can be placed in a toolbar (`SwiftUI.ToolbarItem`).
public struct ToolbarItem<ID: Sendable, Content: View>: View, ToolbarContent {
    public let id: ID?
    public let placement: ToolbarItemPlacement
    public let content: Content

    public init(
        placement: ToolbarItemPlacement = .automatic,
        @ViewBuilder content: () -> Content
    ) where ID == Void {
        self.id = nil
        self.placement = placement
        self.content = content()
    }

    public init(
        id: ID,
        placement: ToolbarItemPlacement = .automatic,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        self.placement = placement
        self.content = content()
    }

    public var body: some View {
        content
            .controlSize(.small)
            .buttonStyle(.borderless)
    }

    public var toolbarBody: _EmptyToolbarContent {
        _EmptyToolbarContent()
    }
}

extension ToolbarItem: _ToolbarItemRepresentable {
    var _toolbarPlacement: ToolbarItemPlacement { placement }
    var _toolbarView: AnyView { AnyView(content) }
}

/// A group of toolbar items (`SwiftUI.ToolbarItemGroup`).
public struct ToolbarItemGroup<Content: View>: View, ToolbarContent {
    public let placement: ToolbarItemPlacement
    public let content: Content

    public init(
        placement: ToolbarItemPlacement = .automatic,
        @ViewBuilder content: () -> Content
    ) {
        self.placement = placement
        self.content = content()
    }

    public var body: some View {
        content
            .controlSize(.small)
            .buttonStyle(.borderless)
    }

    public var toolbarBody: _EmptyToolbarContent {
        _EmptyToolbarContent()
    }
}

extension ToolbarItemGroup: _ToolbarItemRepresentable {
    var _toolbarPlacement: ToolbarItemPlacement { placement }
    var _toolbarView: AnyView { AnyView(HStack(spacing: 8) { content }) }
}

/// A toolbar item or group, whose placement can be read without knowing its types.
protocol _ToolbarItemRepresentable {
    var _toolbarPlacement: ToolbarItemPlacement { get }
    var _toolbarView: AnyView { get }
}

/// One item of a window's toolbar: where it goes and what it shows.
public struct _ToolbarEntry {
    public let placement: ToolbarItemPlacement
    public let view: AnyView
}

/// The items that views ask their window's toolbar to show, in the order the views appear.
public struct ToolbarItemsKey: PreferenceKey {
    public static var defaultValue: [_ToolbarEntry] { [] }

    public static func reduce(value: inout [_ToolbarEntry], nextValue: () -> [_ToolbarEntry]) {
        value += nextValue()
    }
}

/// Splits the content of a `toolbar` into its items: each `ToolbarItem` or `ToolbarItemGroup` with its placement, and
/// any other view as an item of its own with the automatic placement.
func toolbarEntries(in content: Any) -> [_ToolbarEntry] {
    if let item = content as? _ToolbarItemRepresentable {
        return [_ToolbarEntry(placement: item._toolbarPlacement, view: AnyView(
            item._toolbarView.controlSize(.small).buttonStyle(.borderless)))]
    }
    if let tuple = content as? _TupleViewChildren {
        return tuple._children.flatMap(toolbarEntries(in:))
    }
    if content is EmptyView { return [] }
    if let view = content as? any View {
        return [_ToolbarEntry(placement: .automatic, view: AnyView(
            AnyView(view).controlSize(.small).buttonStyle(.borderless)))]
    }
    return []
}

/// The views a `TupleView` holds, in order.
protocol _TupleViewChildren {
    var _children: [Any] { get }
}

extension TupleView: _TupleViewChildren {
    var _children: [Any] { Mirror(reflecting: value).children.map(\.value) }
}

extension View {
    /// Populates the window's toolbar with the specified content (`SwiftUI.View.toolbar(content:)`).
    ///
    /// On macOS the items go to the native toolbar of the window that hosts the view: items placed as `.navigation`
    /// at the leading edge, the others at the trailing edge.
    public func toolbar<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        let entries = toolbarEntries(in: content())
        return transformPreference(ToolbarItemsKey.self) { $0 += entries }
    }
}
