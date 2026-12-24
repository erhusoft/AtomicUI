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
        /// A bar of its own, under the toolbar.
        case accessoryBar(String)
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

    /// A placement of the app's own (`SwiftUI.ToolbarItemPlacement.init(id:)`).
    public init(id: String) { role = .accessoryBar(id) }

    /// In a bar under the toolbar, the one with that name (`SwiftUI.ToolbarItemPlacement.accessoryBar(id:)`).
    public static func accessoryBar<ID: Hashable>(id: ID) -> ToolbarItemPlacement {
        ToolbarItemPlacement(role: .accessoryBar(String(describing: id)))
    }
}

/// An item that can be placed in a toolbar (`SwiftUI.ToolbarItem`).
public struct ToolbarItem<ID, Content: View>: ToolbarContent {
    nonisolated(unsafe) let _id: ID
    nonisolated public let placement: ToolbarItemPlacement
    nonisolated(unsafe) let content: Content
    let isShownByDefault: Bool

    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) where ID == () {
        _id = ()
        self.placement = placement
        self.content = content()
        isShownByDefault = true
    }

    /// An item of a toolbar the user can arrange, known by `id`.
    nonisolated public init(id: String, placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content)
    where ID == String { self.init(id: id, placement: placement, showsByDefault: true, content: content) }

    /// An item that is not there until the user puts it when `showsByDefault` is false.
    nonisolated public init(id: String, placement: ToolbarItemPlacement = .automatic, showsByDefault: Bool,
                            @ViewBuilder content: () -> Content) where ID == String {
        _id = id
        self.placement = placement
        self.content = content()
        isShownByDefault = showsByDefault
    }

    public var body: Never { fatalError() }

    nonisolated public func _entries() -> [_ToolbarEntry]? {
        [_ToolbarEntry(id: _id as? String, placement: placement, view: toolbarStyled(content), isShownByDefault: isShownByDefault)]
    }

    nonisolated public func _entriesView() -> AnyView { AnyView(_ToolbarEntriesView(_entries() ?? [])) }
}

extension ToolbarItem: CustomizableToolbarContent where ID == String {}

extension ToolbarItem: Identifiable where ID: Hashable {
    nonisolated public var id: ID { _id }
}

/// How the controls of a toolbar look unless they say otherwise.
private func toolbarStyled(_ content: some View) -> AnyView {
    AnyView(AnyView(content).environment(\._toolbarLabelStyle, .automatic))
}

/// The items of a group with a name, which says what they are for when there is no room for them
/// (`SwiftUI.LabeledToolbarItemGroupContent`).
public struct LabeledToolbarItemGroupContent<Content: View, Label: View>: _RemoveGlobalActorIsolation, View {
    let content: Content
    let label: Label

    public var body: some View { content }
}

/// A group of toolbar items (`SwiftUI.ToolbarItemGroup`).
public struct ToolbarItemGroup<Content: View>: ToolbarContent {
    nonisolated public let placement: ToolbarItemPlacement
    nonisolated(unsafe) let content: Content
    nonisolated(unsafe) var label: AnyView?

    nonisolated public init(placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> Content) {
        self.placement = placement
        self.content = content()
    }

    /// Items that belong together, with a name for them all.
    nonisolated public init<C: View, L: View>(
        placement: ToolbarItemPlacement = .automatic, @ViewBuilder content: () -> C, @ViewBuilder label: () -> L
    ) where Content == LabeledToolbarItemGroupContent<C, L> {
        self.placement = placement
        let name = label()
        self.content = LabeledToolbarItemGroupContent(content: content(), label: name)
        self.label = AnyView(name)
    }

    public var body: Never { fatalError() }

    nonisolated public func _entries() -> [_ToolbarEntry]? {
        [_ToolbarEntry(placement: placement, view: toolbarStyled(HStack(spacing: 8) { content }), label: label)]
    }

    nonisolated public func _entriesView() -> AnyView { AnyView(_ToolbarEntriesView(_entries() ?? [])) }
}

/// One item of a window's toolbar: where it goes and what it shows.
public struct _ToolbarEntry {
    /// What a toolbar the user can arrange knows the item by.
    public var id: String?
    public var placement: ToolbarItemPlacement
    public var view: AnyView
    /// The name of a group, when it is not that of what it holds.
    var label: AnyView?
    var isShownByDefault = true
    var customization = ToolbarCustomizationBehavior.automatic
    /// Whether it is the field of a search, which is always the last one.
    var isSearch = false
    /// The column of a split view it is in: the sidebar, the middle one, or none of them.
    var column: Int?
    /// Whether it is the button of the sidebar, which is always the first one.
    var isSidebarToggle = false
    /// A space instead of a view, which takes what is left when it is not fixed.
    var spacer: SpacerSizing?

    init(id: String? = nil, placement: ToolbarItemPlacement, view: AnyView, label: AnyView? = nil,
         isShownByDefault: Bool = true, spacer: SpacerSizing? = nil) {
        self.id = id
        self.placement = placement
        self.view = view
        self.label = label
        self.isShownByDefault = isShownByDefault
        self.spacer = spacer
    }
}

/// The items that views ask their window's toolbar to show, in the order the views appear.
public struct ToolbarItemsKey: PreferenceKey {
    public static var defaultValue: [_ToolbarEntry] { [] }

    public static func reduce(value: inout [_ToolbarEntry], nextValue: () -> [_ToolbarEntry]) {
        value += nextValue()
    }
}

nonisolated extension View {
    /// Puts items in the toolbar of the window (`SwiftUI.View.toolbar(content:)`).
    ///
    /// The items placed as `.navigation` go before the title, those of `.principal`, `.status` and `.secondaryAction` in
    /// the middle, and the others at the end. The ones of a view go before those of the views in it.
    nonisolated public func toolbar<Content: ToolbarContent>(@ToolbarContentBuilder content: () -> Content) -> some View {
        toolbarItems(content())
    }

    /// Puts items in the toolbar that the user can arrange, in what is kept under `id`
    /// (`SwiftUI.View.toolbar(id:content:)`).
    nonisolated public func toolbar<Content: CustomizableToolbarContent>(
        id: String, @ToolbarContentBuilder content: () -> Content
    ) -> some View {
        toolbarItems(content()).transformPreference(ToolbarSettingsKey.self) { $0.customizationID = id }
    }

    /// Puts views in the toolbar, each as an item of its own (`SwiftUI.View.toolbar(content:)`).
    nonisolated public func toolbar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        toolbarItems(_ToolbarViews(content: content()))
    }

    @ViewBuilder nonisolated private func toolbarItems<Content: ToolbarContent>(_ content: Content) -> some View {
        if let entries = content._entries() {
            transformPreference(ToolbarItemsKey.self) { $0 = entries + $0 }
        } else {
            background { content._entriesView().allowsHitTesting(false).accessibilityHidden(true) }
        }
    }
}

/// The views given to a toolbar without an item around them.
private struct _ToolbarViews<Content: View>: ToolbarContent {
    nonisolated(unsafe) let content: Content

    nonisolated init(content: Content) { self.content = content }

    var body: Never { fatalError() }

    nonisolated func _entries() -> [_ToolbarEntry]? { Self.entries(in: content) }
    nonisolated func _entriesView() -> AnyView { AnyView(_ToolbarEntriesView(Self.entries(in: content))) }

    nonisolated private static func entries(in content: Any) -> [_ToolbarEntry] {
        if let tuple = content as? _TupleViewChildren { return tuple._children.flatMap(entries(in:)) }
        guard !(content is EmptyView), let view = content as? any View else { return [] }
        return [_ToolbarEntry(placement: .automatic, view: toolbarStyled(AnyView(view)))]
    }
}

/// The views a `TupleView` holds, in order.
protocol _TupleViewChildren {
    var _children: [Any] { get }
}

extension TupleView: _TupleViewChildren {
    var _children: [Any] { Mirror(reflecting: value).children.map(\.value) }
}
