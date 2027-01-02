import Foundation
@_spi(Host) import AtomicCore

/// Visibility options for columns in a navigation split view (`SwiftUI.NavigationSplitViewVisibility`).
public struct NavigationSplitViewVisibility: Equatable, Hashable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable {
        case automatic
        case all
        case doubleColumn
        case detailOnly
    }

    public let kind: Kind

    public init(kind: Kind) {
        self.kind = kind
    }

    public static let automatic = NavigationSplitViewVisibility(kind: .automatic)
    public static let all = NavigationSplitViewVisibility(kind: .all)
    public static let doubleColumn = NavigationSplitViewVisibility(kind: .doubleColumn)
    public static let detailOnly = NavigationSplitViewVisibility(kind: .detailOnly)

    /// The columns it shows: in SwiftUI `automatic` is `doubleColumn` left to the split view, and compares equal to it.
    private var shownKind: Kind { kind == .automatic ? .doubleColumn : kind }

    public static func == (lhs: Self, rhs: Self) -> Bool { lhs.shownKind == rhs.shownKind }

    public func hash(into hasher: inout Hasher) { hasher.combine(shownKind) }
}

/// Kept in the form SwiftUI uses, so that what one wrote the other reads [O: small program].
extension NavigationSplitViewVisibility: Codable {
    private enum CodingKeys: CodingKey { case kind, isAutomatic }

    public func encode(to encoder: any Encoder) throws {
        var values = encoder.container(keyedBy: CodingKeys.self)
        try values.encode(kind == .detailOnly ? 0 : kind == .all ? 2 : 1, forKey: .kind)
        try values.encode(kind == .automatic, forKey: .isAutomatic)
    }

    public init(from decoder: any Decoder) throws {
        let values = try decoder.container(keyedBy: CodingKeys.self)
        let number = try values.decode(Int.self, forKey: .kind)
        guard (0...2).contains(number) else {
            throw DecodingError.dataCorruptedError(forKey: .kind, in: values, debugDescription: "Unknown visibility \(number)")
        }
        let isAutomatic = try values.decode(Bool.self, forKey: .isAutomatic)
        self.init(kind: isAutomatic ? .automatic : [.detailOnly, .doubleColumn, .all][number])
    }
}

/// Environment flag set by `WindowGroup` on its root content so only a top-level
/// `NavigationSplitView` claims the window's split titlebar chrome.
private struct SceneRootSplitKey: EnvironmentKey {
    static let defaultValue = false
}

private struct SceneTitlebarHeightKey: EnvironmentKey {
    static let defaultValue: Double = 52
}

private struct UsesNativeSidebarBackdropKey: EnvironmentKey {
    static let defaultValue: Bool = false
}

extension EnvironmentValues {
    @_spi(Host) public var _isSceneRoot: Bool {
        get { self[SceneRootSplitKey.self] }
        set { self[SceneRootSplitKey.self] = newValue }
    }

    @_spi(Host) public var _sceneTitlebarHeight: Double {
        get { self[SceneTitlebarHeightKey.self] }
        set { self[SceneTitlebarHeightKey.self] = newValue }
    }

    @_spi(Host) public var _usesNativeSidebarBackdrop: Bool {
        get { self[UsesNativeSidebarBackdropKey.self] }
        set { self[UsesNativeSidebarBackdropKey.self] = newValue }
    }
}

/// Describes the split-titlebar geometry requested by a scene-root `NavigationSplitView`.
struct _SplitViewWindowChrome: Equatable, Sendable {
    var sidebarWidth: Double
    var showsSidebar: Bool
    var titlebarHeight: Double
    var usesTranslucentSidebar: Bool = true
}

/// Bubbled up to `NSHostingView` ONLY when a `NavigationSplitView` is at the scene root.
struct _SplitViewWindowChromeKey: PreferenceKey {
    static let defaultValue: _SplitViewWindowChrome? = nil
    static func reduce(value: inout _SplitViewWindowChrome?, nextValue: () -> _SplitViewWindowChrome?) {
        if value == nil { value = nextValue() }
    }
}

/// Column width preference set via `.navigationSplitViewColumnWidth(...)`.
struct _SplitColumnWidth: Equatable, Sendable {
    var min: CGFloat?
    var ideal: CGFloat
    var max: CGFloat?
}

private struct SplitColumnWidthPreference: PreferenceKey {
    static let defaultValue: _SplitColumnWidth? = nil

    static func reduce(value: inout _SplitColumnWidth?, nextValue: () -> _SplitColumnWidth?) {
        value = value ?? nextValue()
    }
}

nonisolated extension View {
    /// Sets a fixed width for a column in a `NavigationSplitView`.
    public func navigationSplitViewColumnWidth(_ width: Double) -> some View {
        frame(width: width)
            .preference(key: SplitColumnWidthPreference.self, value: _SplitColumnWidth(min: width, ideal: width, max: width))
    }

    /// Sets flexible width bounds for a column in a `NavigationSplitView`.
    public func navigationSplitViewColumnWidth(
        min: CGFloat? = nil,
        ideal: Double,
        max: CGFloat? = nil
    ) -> some View {
        frame(minWidth: min, idealWidth: ideal, maxWidth: max)
            .preference(key: SplitColumnWidthPreference.self, value: _SplitColumnWidth(min: min, ideal: ideal, max: max))
    }
}

/// What the links of a column of a split view show in the next one.
private struct _ColumnLinks {
    private let shared = Navigator()
    var page: AnyView?
    var presentation: UUID?
    /// The types of value that have a destination, to draw the column again when one appears.
    var types: Set<ObjectIdentifier> = []

    /// What takes the place of the next column.
    var shown: AnyView? { presentation.flatMap { shared.presented[$0] } ?? page }

    func navigator(_ links: Binding<_ColumnLinks>) -> Navigator {
        let shared = shared
        shared.isColumn = true
        shared.push = { links.wrappedValue.page = $0 }
        // A value without a destination leaves the column as it is.
        shared.pushValue = { value in
            if let page = shared.destinations[ObjectIdentifier(type(of: value.base) as Any.Type)]?(value.base) {
                links.wrappedValue.page = page
            }
        }
        shared.pop = { links.wrappedValue.page = nil }
        shared.present = { id, _ in links.wrappedValue.presentation = id }
        shared.withdraw = { id in if links.wrappedValue.presentation == id { links.wrappedValue.presentation = nil } }
        return shared
    }
}

nonisolated private extension View {
    /// Takes no room and draws nothing while the column of this view is closed.
    func _column(isShown: Bool) -> some View {
        hidden(!isShown).frame(width: isShown ? nil : 0, alignment: .leading)
    }
}

private struct _LinkedColumn<Own: View>: _RemoveGlobalActorIsolation, View {
    let shown: AnyView?
    let own: Own

    var body: some View {
        if let shown { shown } else { own }
    }
}

/// A view that presents views in two or three columns (`SwiftUI.NavigationSplitView`).
///
/// - When placed at the root of a `WindowGroup` scene (`_isSceneRoot == true`), it adopts
///   macOS split-window chrome: the sidebar extends full height behind the traffic lights,
///   the vertical divider crosses through the titlebar, and the titlebar/toolbar region
///   stays scoped over the content/detail area rather than spanning the full window width.
/// - When embedded inside another view (`_isSceneRoot == false`), it renders purely inline
///   within its proposed frame without modifying the hosting window's titlebar.
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: _RemoveGlobalActorIsolation, View {
    public let sidebar: Sidebar
    public let content: Content
    public let detail: Detail

    private let externalVisibility: Binding<NavigationSplitViewVisibility>?
    @State private var internalVisibility: NavigationSplitViewVisibility = .automatic
    @State private var sidebarBounds: _SplitColumnWidth?
    @State private var resizedSidebar: CGFloat?
    @State private var sidebarDragStart: CGFloat?
    /// Whether the divider of the sidebar is held, which keeps it while the drag closes the sidebar.
    @State private var isDraggingSidebar = false
    @State private var contentBounds: _SplitColumnWidth?
    @State private var detailBounds: _SplitColumnWidth?
    @State private var availableWidth: CGFloat?
    @State private var measuredContent: CGFloat?
    @State private var resizedContent: CGFloat?
    @State private var contentDragStart: CGFloat?
    /// The title of the middle column, which goes before that of the last one.
    @State private var contentTitle = ""
    @State private var sidebarLinks = _ColumnLinks()
    @State private var contentLinks = _ColumnLinks()
    @State private var detailStack = _DetailStackHost()
    @Environment(\._isSceneRoot) private var isSceneRoot
    @Environment(\._windowReference) private var windowReference
    @Environment(\._sceneTitlebarHeight) private var sceneTitlebarHeight
    @Environment(\._usesNativeSidebarBackdrop) private var usesNativeSidebarBackdrop
    @Environment(\.colorScheme) private var colorScheme

    private static var hasMiddleColumn: Bool { Content.self != EmptyView.self }
    private static var defaultSidebarWidth: Double { 140 }
    private static var defaultContentWidth: Double { 200 }
    private static var defaultDetailMinimumWidth: Double { 0 }
    private static var dividerWidth: Double { 1 }

    /// Creates a three-column navigation split view.
    public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.externalVisibility = nil
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    /// Creates a three-column navigation split view with programmatic column visibility.
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.externalVisibility = columnVisibility
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    /// The Mac always shows its columns side by side, so the preferred one of a narrow window is not used.
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar, @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail
    ) {
        self.init(columnVisibility: columnVisibility, sidebar: sidebar, content: content, detail: detail)
    }

    public init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar, @ViewBuilder content: () -> Content, @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, content: content, detail: detail)
    }

    private var visibility: NavigationSplitViewVisibility {
        externalVisibility?.wrappedValue ?? internalVisibility
    }

    private func setVisibility(_ newValue: NavigationSplitViewVisibility) {
        if let externalVisibility {
            externalVisibility.wrappedValue = newValue
        } else {
            internalVisibility = newValue
        }
    }

    private var showsSidebar: Bool {
        switch visibility.kind {
        case .automatic, .all:
            return true
        case .doubleColumn:
            return !Self.hasMiddleColumn
        case .detailOnly:
            return false
        }
    }

    private var showsContent: Bool {
        guard Self.hasMiddleColumn else { return false }
        switch visibility.kind {
        case .automatic, .all, .doubleColumn:
            return true
        case .detailOnly:
            return false
        }
    }

    /// The divider after the sidebar. Dragged to less than half of the narrowest the sidebar can be, it closes the
    /// sidebar, and dragged back to half of the width the sidebar likes, it opens it again, before the pointer is let
    /// go, as the sidebar of an `NSSplitView` does. While the sidebar is closed the divider takes no room.
    private func sidebarDivider(width: CGFloat, minimum: CGFloat, maximum: CGFloat) -> some View {
        let ideal = sidebarBounds?.ideal ?? CGFloat(Self.defaultSidebarWidth)
        return _ResizableSplitDivider(axis: .horizontal, isSidebarEdge: true, onStart: {
            sidebarDragStart = width
            isDraggingSidebar = true
        }, onEnd: {
            isDraggingSidebar = false
        }, showsLine: showsSidebar) { offset in
            guard let sidebarDragStart else { return }
            let proposed = sidebarDragStart + offset
            if showsSidebar {
                if proposed < minimum / 2 {
                    // A closed sidebar comes back with the width it likes.
                    resizedSidebar = nil
                    setVisibility(Self.hasMiddleColumn ? .doubleColumn : .detailOnly)
                    return
                }
                if offset == 0, resizedSidebar == nil { return }
                resizedSidebar = min(maximum, max(minimum, proposed))
            } else if proposed >= ideal / 2 {
                resizedSidebar = min(maximum, max(minimum, proposed))
                setVisibility(.all)
            }
        }
        .frame(width: showsSidebar ? nil : 0)
    }

    private func toggleSidebar() {
        withAnimation(.easeInOut(duration: 0.22)) {
            if showsSidebar {
                setVisibility(Self.hasMiddleColumn ? .doubleColumn : .detailOnly)
            } else {
                setVisibility(.all)
            }
        }
    }

    @Environment(\._sidebarSearch) private var sidebarSearch
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.navigationSplitViewStyle) private var splitStyle

    public var body: some View {
        // What the commands of the sidebar act on.
        windowReference?.sidebar = _WindowPane(isShown: showsSidebar, toggle: toggleSidebar)
        let isDark = colorScheme == .dark
        let sidebarSurface = _ListMetrics.sidebarSurface(isDark: isDark)
        let sidebarNavigator = sidebarLinks.navigator($sidebarLinks), contentNavigator = contentLinks.navigator($contentLinks)
        // As the title bar of AppKit, which changes when the window is not the active one.
        let titlebarShade: Double = activeState == .inactive ? (isDark ? 40 : 240) : (isDark ? 56 : 252)
        let titlebarSurface = Color(red: titlebarShade / 255, green: titlebarShade / 255, blue: titlebarShade / 255)
        let contentMinimum: CGFloat = contentBounds?.min ?? min(Self.defaultContentWidth, contentBounds?.max ?? .infinity)
        let detailMinimum: CGFloat = detailBounds?.min ?? min(Self.defaultDetailMinimumWidth, detailBounds?.max ?? .infinity)
        let sidebarMinimum: CGFloat = sidebarBounds?.min ?? min(Self.defaultSidebarWidth, sidebarBounds?.max ?? .infinity)
        let sidebarRoom: CGFloat? = availableWidth.map { $0 - contentMinimum - detailMinimum - 2 * Self.dividerWidth }
        // Without a maximum of its own the sidebar can take all the room the other columns leave, as in SwiftUI.
        let sidebarLimit: CGFloat = showsContent ? sidebarRoom ?? .infinity
            : availableWidth.map { $0 - detailMinimum - Self.dividerWidth } ?? .infinity
        let sidebarMaximum: CGFloat = max(sidebarMinimum, min(sidebarBounds?.max ?? .infinity, sidebarLimit))
        let sidebarWidth: CGFloat = min(sidebarMaximum, max(sidebarMinimum, resizedSidebar ?? sidebarBounds?.ideal ?? CGFloat(Self.defaultSidebarWidth)))
        let remainingWidth: CGFloat? = availableWidth.map { $0 - (showsSidebar ? sidebarWidth + Self.dividerWidth : 0) }
        let contentRoom: CGFloat? = remainingWidth.map { $0 - detailMinimum - Self.dividerWidth }
        let contentMaximum: CGFloat = max(contentMinimum, min(contentBounds?.max ?? .infinity, contentRoom ?? .infinity))
        let contentWidth: CGFloat? = min(contentMaximum, max(contentMinimum, resizedContent ?? contentBounds?.ideal ?? CGFloat(Self.defaultContentWidth)))
        let titlebarH = max(28, sceneTitlebarHeight)
        let isProminentDetail = splitStyle is ProminentDetailNavigationSplitViewStyle
        let sidebarFill: Color
        if isSceneRoot && !isProminentDetail && usesNativeSidebarBackdrop {
            #if os(Windows)
            // Windows 11 Acrylic lets more behind-window contrast bleed through than macOS sidebar vibrancy;
            // apply a frosted veil in both schemes so light mode stays bright over dark windows and dark mode stays charcoal.
            sidebarFill = isDark
                ? Color(red: 20.0 / 255.0, green: 20.0 / 255.0, blue: 24.0 / 255.0, opacity: 0.48)
                : Color(red: 242.0 / 255.0, green: 242.0 / 255.0, blue: 245.0 / 255.0, opacity: 0.72)
            #else
            sidebarFill = .clear
            #endif
        } else {
            sidebarFill = sidebarSurface
        }

        let sidebarColumn = VStack(spacing: 0) {
            if let sidebarSearch { sidebarSearch.modifier(Searchable._InSidebar()) }
            sidebar.environment(\._sidebarSearch, nil)
        }
            // Nothing covers what would show behind the buttons of the window.
            .transformEnvironment(\._scrollSettings) { ($0.staysInSafeArea, $0.hidesBarStrip) = (isSceneRoot, true) }
            .safeAreaPadding(.top, isSceneRoot ? titlebarH : 0)
            .onPreferenceChange(SplitColumnWidthPreference.self) { sidebarBounds = $0 }
            .frame(width: sidebarWidth)
            .frame(maxHeight: .infinity)
            .background(sidebarFill)
            .overlay(alignment: .top) {
                if isSceneRoot {
                    // The button of the sidebar and the title are in the toolbar of the window.
                    Color.clear.frame(height: titlebarH).windowDragHandle()
                }
            }
            ._clippedContainer()
            ._toolbarColumn(0)
            .environment(\._isInSidebar, true)
            .environment(\.navigator, sidebarNavigator)
            .onPreferenceChange(NavigationDestinationsKey.self) { sidebarLinks.types = $0 }
            .environment(\._isSceneRoot, false)
            // The window has the title of the other columns.
            .transformPreference(NavigationTitleKey.self) { $0 = "" }
            .transformPreference(NavigationSubtitleKey.self) { $0 = "" }
            ._column(isShown: showsSidebar)

        let detailRegion = VStack(alignment: .leading, spacing: 0) {
            if isSceneRoot {
                // Split titlebar scoped to the content + detail region (never over the sidebar).
                titlebarSurface
                    .frame(maxWidth: .infinity)
                    .frame(height: titlebarH)
                    .windowDragHandle()
            }

            // Content and detail sit below the titlebar, so their divider stops at y = titlebarH.
            HStack(spacing: 0) {
                if Self.hasMiddleColumn {
                    // What a link of the sidebar shows takes the place of the next column.
                    _LinkedColumn(shown: sidebarLinks.shown, own: content)
                        .environment(\.navigator, contentNavigator)
                        .onPreferenceChange(NavigationDestinationsKey.self) { contentLinks.types = $0 }
                        .onPreferenceChange(SplitColumnWidthPreference.self) { contentBounds = $0 }
                        .frame(minWidth: contentMinimum, maxHeight: .infinity)
                        .frame(width: contentWidth)
                        .onGeometryChange(for: CGFloat.self) { $0.size.width } action: { measuredContent = $0 }
                        ._clippedContainer()
                        ._toolbarColumn(1)
                        .environment(\._isSceneRoot, false)
                        .onPreferenceChange(NavigationTitleKey.self) { contentTitle = $0 }
                        ._column(isShown: showsContent)
                }
                if showsContent {
                    _ResizableSplitDivider(axis: .horizontal, onStart: {
                        contentDragStart = contentWidth ?? measuredContent
                    }) { offset in
                        guard let contentDragStart else { return }
                        if offset == 0, resizedContent == nil { return }
                        resizedContent = min(contentMaximum, max(contentMinimum, contentDragStart + offset))
                    }
                    .zIndex(1)
                }

                _DetailStackContainer(host: detailStack) {
                    _LinkedColumn(shown: Self.hasMiddleColumn ? contentLinks.shown : sidebarLinks.shown, own: detail)
                }
                    .onPreferenceChange(SplitColumnWidthPreference.self) { detailBounds = $0 }
                    .frame(minWidth: showsContent ? detailMinimum : nil, maxWidth: .infinity,
                           maxHeight: .infinity)
                    ._clippedContainer()
                    ._toolbarColumn(nil)
                    .transformPreference(NavigationTitleKey.self) { if showsContent, !contentTitle.isEmpty { $0 = "" } }
                    .environment(\._isSceneRoot, false)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .overlay(alignment: .top) {
            // The line under the title bar is over the first point of the content and detail.
            if isSceneRoot {
                Color.black.opacity(isDark ? 1 : 0.155)
                    .frame(height: 1)
                    .padding(.top, titlebarH)
                    .allowsHitTesting(false)
            }
        }
        ._clippedContainer()

        let splitLayout: AnyView = if isProminentDetail {
            // Prominent detail keeps the detail column at full width and overlays the sidebar on the leading edge.
            AnyView(
                ZStack(alignment: .leading) {
                    detailRegion
                    if showsSidebar || isDraggingSidebar {
                        HStack(spacing: 0) {
                            sidebarColumn
                            sidebarDivider(width: sidebarWidth, minimum: sidebarMinimum, maximum: sidebarMaximum)
                        }
                        .shadow(color: Color.black.opacity(isDark ? 0.45 : 0.18), radius: 10, x: 2, y: 0)
                    }
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            )
        } else {
            AnyView(
                HStack(spacing: 0) {
                    // A column that is closed keeps its views, with their state and what they ask of the toolbar.
                    sidebarColumn

                    if showsSidebar || isDraggingSidebar {
                        // Only the sidebar divider extends all the way to y = 0 through the titlebar.
                        sidebarDivider(width: sidebarWidth, minimum: sidebarMinimum, maximum: sidebarMaximum)
                            .zIndex(1)
                    }

                    detailRegion
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            )
        }

        return splitLayout
            ._expanding()
            ._accessibilityContainer(.split)
            .onGeometryChange(for: CGFloat.self) { $0.size.width } action: {
                availableWidth = $0
                // A visibility left to the split view says what it shows once it is laid out, as in SwiftUI.
                if externalVisibility?.wrappedValue.kind == .automatic { externalVisibility?.wrappedValue = .all }
            }
            .transformPreference(SplitColumnWidthPreference.self) { $0 = nil }
            .transformPreference(_SplitToolbarKey.self) {
                $0 = _SplitToolbar(isSidebarShown: showsSidebar, sidebarWidth: Double(sidebarWidth),
                                   contentWidth: showsContent ? Double(contentWidth ?? measuredContent ?? 0) : nil, toggle: toggleSidebar)
            }
            .preference(
                key: _SplitViewWindowChromeKey.self,
                value: isSceneRoot
                    ? _SplitViewWindowChrome(
                        sidebarWidth: showsSidebar ? sidebarWidth : 0,
                        showsSidebar: showsSidebar,
                        titlebarHeight: titlebarH,
                        usesTranslucentSidebar: !isProminentDetail && showsSidebar
                    )
                    : nil
            )
    }
}

extension NavigationSplitView where Content == EmptyView {
    /// Creates a two-column navigation split view.
    public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.externalVisibility = nil
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }

    /// Creates a two-column navigation split view with programmatic column visibility.
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.externalVisibility = columnVisibility
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }
}

extension NavigationSplitView where Content == EmptyView {
    public init(
        columnVisibility: Binding<NavigationSplitViewVisibility>,
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail
    ) {
        self.init(columnVisibility: columnVisibility, sidebar: sidebar, detail: detail)
    }

    public init(
        preferredCompactColumn: Binding<NavigationSplitViewColumn>,
        @ViewBuilder sidebar: () -> Sidebar, @ViewBuilder detail: () -> Detail
    ) {
        self.init(sidebar: sidebar, detail: detail)
    }
}

/// Hosts the active pushed page of a `NavigationStack` nested inside a `NavigationSplitView`'s detail column,
/// so pushing a destination covers the full detail column just as SwiftUI does on macOS.
final class _DetailStackHost: ObservableObject, @unchecked Sendable {
    @Published var activePage: AnyView?
    private var ownerID: ObjectIdentifier?

    func present(_ page: AnyView?, owner: ObjectIdentifier) {
        if let page {
            ownerID = owner
            activePage = page
        } else if ownerID == owner {
            ownerID = nil
            activePage = nil
        }
    }

    func clear(owner: ObjectIdentifier) {
        guard ownerID == owner else { return }
        ownerID = nil
        activePage = nil
    }
}

private struct _DetailStackHostKey: EnvironmentKey {
    static let defaultValue: _DetailStackHost? = nil
}

extension EnvironmentValues {
    var _detailStackHost: _DetailStackHost? {
        get { self[_DetailStackHostKey.self] }
        set { self[_DetailStackHostKey.self] = newValue }
    }
}

private struct _DetailStackContainer<Content: View>: _RemoveGlobalActorIsolation, View {
    @ObservedObject var host: _DetailStackHost
    let content: Content

    init(host: _DetailStackHost, @ViewBuilder content: () -> Content) {
        self._host = ObservedObject(wrappedValue: host)
        self.content = content()
    }

    var body: some View {
        ZStack {
            content
                ._page(isActive: host.activePage == nil)
            if let page = host.activePage {
                page
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                    .environment(\._detailStackHost, nil)
            }
        }
        .environment(\._detailStackHost, host)
    }
}
