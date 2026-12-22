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
}

/// Environment flag set by `WindowGroup` on its root content so only a top-level
/// `NavigationSplitView` claims the window's split titlebar chrome.
private struct SceneRootSplitKey: EnvironmentKey {
    static let defaultValue = false
}

private struct SceneWindowTitleKey: EnvironmentKey {
    static let defaultValue: String = ""
}

private struct SceneTitlebarHeightKey: EnvironmentKey {
    static let defaultValue: Double = 52
}

extension EnvironmentValues {
    @_spi(Host) public var _isSceneRoot: Bool {
        get { self[SceneRootSplitKey.self] }
        set { self[SceneRootSplitKey.self] = newValue }
    }

    @_spi(Host) public var _sceneWindowTitle: String {
        get { self[SceneWindowTitleKey.self] }
        set { self[SceneWindowTitleKey.self] = newValue }
    }

    @_spi(Host) public var _sceneTitlebarHeight: Double {
        get { self[SceneTitlebarHeightKey.self] }
        set { self[SceneTitlebarHeightKey.self] = newValue }
    }
}

/// Describes the split-titlebar geometry requested by a scene-root `NavigationSplitView`.
struct _SplitViewWindowChrome: Equatable, Sendable {
    var sidebarWidth: Double
    var showsSidebar: Bool
    var titlebarHeight: Double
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
    var min: Double?
    var ideal: Double
    var max: Double?
}

private struct SplitColumnWidthPreference: PreferenceKey {
    static let defaultValue: _SplitColumnWidth? = nil

    static func reduce(value: inout _SplitColumnWidth?, nextValue: () -> _SplitColumnWidth?) {
        value = value ?? nextValue()
    }
}

extension View {
    /// Sets a fixed width for a column in a `NavigationSplitView`.
    public func navigationSplitViewColumnWidth(_ width: Double) -> some View {
        frame(width: width)
            .preference(key: SplitColumnWidthPreference.self, value: _SplitColumnWidth(min: width, ideal: width, max: width))
    }

    /// Sets flexible width bounds for a column in a `NavigationSplitView`.
    public func navigationSplitViewColumnWidth(
        min: Double? = nil,
        ideal: Double,
        max: Double? = nil
    ) -> some View {
        frame(minWidth: min, idealWidth: ideal, maxWidth: max)
            .preference(key: SplitColumnWidthPreference.self, value: _SplitColumnWidth(min: min, ideal: ideal, max: max))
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
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View {
    public let sidebar: Sidebar
    public let content: Content
    public let detail: Detail

    private let externalVisibility: Binding<NavigationSplitViewVisibility>?
    @State private var internalVisibility: NavigationSplitViewVisibility = .automatic
    @State private var sidebarBounds: _SplitColumnWidth?
    @State private var resizedSidebar: Double?
    @State private var sidebarDragStart: Double?
    @State private var contentBounds: _SplitColumnWidth?
    @State private var detailBounds: _SplitColumnWidth?
    @State private var availableWidth: Double?
    @State private var measuredContent: Double?
    @State private var resizedContent: Double?
    @State private var contentDragStart: Double?
    @Environment(\._isSceneRoot) private var isSceneRoot
    @Environment(\._sceneWindowTitle) private var windowTitle
    @Environment(\._sceneTitlebarHeight) private var sceneTitlebarHeight
    @Environment(\.colorScheme) private var colorScheme

    private static var hasMiddleColumn: Bool { Content.self != EmptyView.self }
    private static var defaultSidebarWidth: Double { 200 }
    private static var defaultContentWidth: Double { 240 }
    private static var defaultDetailMinimumWidth: Double { 160 }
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

    private func toggleSidebar() {
        if showsSidebar {
            setVisibility(Self.hasMiddleColumn ? .doubleColumn : .detailOnly)
        } else {
            setVisibility(.all)
        }
    }

    public var body: some View {
        let isDark = colorScheme == .dark
        let sidebarSurface = Color(white: isDark ? 0.14 : 0.945)
        let titlebarSurface = Color(white: isDark ? 0.16 : 0.96)
        let titlebarSeparator = Color(white: isDark ? 0.0 : 0.0, opacity: isDark ? 0.65 : 0.12)
        let contentMinimum = contentBounds?.min ?? min(Self.defaultContentWidth, contentBounds?.max ?? .infinity)
        let detailMinimum = detailBounds?.min ?? min(Self.defaultDetailMinimumWidth, detailBounds?.max ?? .infinity)
        let sidebarMinimum = sidebarBounds?.min ?? min(160, sidebarBounds?.max ?? .infinity)
        let sidebarRoom = availableWidth.map { $0 - contentMinimum - detailMinimum - 2 * Self.dividerWidth }
        let sidebarLimit = showsContent ? sidebarRoom ?? .infinity : .infinity
        let sidebarMaximum = max(sidebarMinimum, min(sidebarBounds?.max ?? 420, sidebarLimit))
        let sidebarWidth = min(sidebarMaximum, max(sidebarMinimum, resizedSidebar ?? sidebarBounds?.ideal ?? Self.defaultSidebarWidth))
        let remainingWidth = availableWidth.map { $0 - (showsSidebar ? sidebarWidth + Self.dividerWidth : 0) }
        let contentRoom = remainingWidth.map { $0 - detailMinimum - Self.dividerWidth }
        let contentMaximum = max(contentMinimum, min(contentBounds?.max ?? .infinity, contentRoom ?? .infinity))
        let contentWidth = (resizedContent ?? contentBounds?.ideal).map { min(contentMaximum, max(contentMinimum, $0)) }
        let titlebarH = max(28, sceneTitlebarHeight)

        let splitLayout = HStack(spacing: 0) {
            if showsSidebar {
                sidebar
                    .safeAreaPadding(.top, isSceneRoot ? titlebarH : 0)
                    .onPreferenceChange(SplitColumnWidthPreference.self) { sidebarBounds = $0 }
                    .frame(width: sidebarWidth)
                    .frame(maxHeight: .infinity, alignment: .topLeading)
                    .background(sidebarSurface)
                    .overlay(alignment: .top) {
                        if isSceneRoot {
                            HStack(spacing: 0) {
                                Button(action: toggleSidebar) {
                                    Image(systemName: "sidebar.left")
                                }
                                .buttonStyle(.borderless)
                                .padding(.leading, 84)
                                Spacer()
                            }
                            .frame(height: titlebarH)
                            .windowDragHandle()
                        }
                    }
                    .clipped()
                    .environment(\._isInSidebar, true)
                    .environment(\._isSceneRoot, false)

                // Only the sidebar divider extends all the way to y = 0 through the titlebar.
                _ResizableSplitDivider(axis: .horizontal, onStart: {
                    sidebarDragStart = sidebarWidth
                }) { offset in
                    guard let sidebarDragStart else { return }
                    if offset == 0, resizedSidebar == nil { return }
                    resizedSidebar = min(sidebarMaximum, max(sidebarMinimum, sidebarDragStart + offset))
                }
            }

            VStack(alignment: .leading, spacing: 0) {
                if isSceneRoot {
                    // Split titlebar scoped to the content + detail region (never over the sidebar).
                    HStack(spacing: 10) {
                        if !showsSidebar {
                            Button(action: toggleSidebar) {
                                Image(systemName: "sidebar.left")
                            }
                            .buttonStyle(.borderless)
                            .padding(.leading, 84)
                        }
                        if !windowTitle.isEmpty {
                            Text(windowTitle)
                                .font(.system(size: 15, weight: .semibold))
                                .padding(.leading, showsSidebar ? 14 : 4)
                        }
                        Spacer()
                    }
                    .frame(maxWidth: .infinity)
                    .frame(height: titlebarH)
                    .background(titlebarSurface)
                    .windowDragHandle()

                    // Horizontal separator only below the content + detail titlebar.
                    titlebarSeparator
                        .frame(maxWidth: .infinity)
                        .frame(height: 1)
                }

                // Content and detail sit below the titlebar, so their divider stops at y = titlebarH.
                HStack(spacing: 0) {
                    if showsContent {
                        content
                            .onPreferenceChange(SplitColumnWidthPreference.self) { contentBounds = $0 }
                            .frame(minWidth: contentMinimum, maxHeight: .infinity, alignment: .topLeading)
                            .frame(width: contentWidth, alignment: .topLeading)
                            .onGeometryChange(for: Double.self) { $0.size.width } action: { measuredContent = $0 }
                            .clipped()
                            .environment(\._isSceneRoot, false)

                        _ResizableSplitDivider(axis: .horizontal, onStart: {
                            contentDragStart = contentWidth ?? measuredContent
                        }) { offset in
                            guard let contentDragStart else { return }
                            if offset == 0, resizedContent == nil { return }
                            resizedContent = min(contentMaximum, max(contentMinimum, contentDragStart + offset))
                        }
                    }

                    detail
                        .onPreferenceChange(SplitColumnWidthPreference.self) { detailBounds = $0 }
                        .frame(minWidth: showsContent ? detailMinimum : nil, maxWidth: .infinity,
                               maxHeight: .infinity, alignment: .topLeading)
                        .clipped()
                        .environment(\._isSceneRoot, false)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
            .clipped()
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)

        return splitLayout
            .onGeometryChange(for: Double.self) { $0.size.width } action: { availableWidth = $0 }
            .transformPreference(SplitColumnWidthPreference.self) { $0 = nil }
            .preference(
                key: _SplitViewWindowChromeKey.self,
                value: isSceneRoot
                    ? _SplitViewWindowChrome(
                        sidebarWidth: showsSidebar ? sidebarWidth : 0,
                        showsSidebar: showsSidebar,
                        titlebarHeight: titlebarH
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
