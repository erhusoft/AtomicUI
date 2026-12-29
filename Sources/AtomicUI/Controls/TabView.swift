@_spi(Host) import AtomicCore
#if os(macOS) || os(Windows)
import AtomicRender
#endif

/// A view that switches between multiple child views using interactive user interface elements (`SwiftUI.TabView`).
///
/// The tabs are the views written in its content, one by one or with `ForEach`; a `tabItem` inside the body of another
/// view is not seen.
public struct TabView<SelectionValue: Hashable, Content: View>: _RemoveGlobalActorIsolation, View {
    public let selection: Binding<SelectionValue>?
    public let content: Content

    /// The tab chosen when there is no selection to follow.
    @State private var chosen = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlSize) private var controlSize
    @Environment(\.tabViewStyle) private var style
    @Environment(\._tabCustomization) private var customization
    @Environment(\._tabSidebarParts) private var parts

    public init(
        selection: Binding<SelectionValue>? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.selection = selection
        self.content = content()
    }

    public var body: some View {
        let entries = tabEntries(of: content).filter { tab in
            !tab.isHidden && tab.customizationID.map { customization?.wrappedValue[sidebarVisibility: $0] != .hidden } ?? true
        }
        let tabs = entries.filter { !$0.isHeader }
        let choose: (TabPage) -> Void = { page in
            if page.entry.isDisabled { return }
            chosen = page.id
            if let selection, let value = page.entry.tag?.base as? SelectionValue { selection.wrappedValue = value }
        }
        let current: Int = if let selection {
            tabs.firstIndex { $0.tag == AnyHashable(selection.wrappedValue) } ?? 0
        } else {
            min(chosen, max(0, tabs.count - 1))
        }
        let pages = tabs.enumerated().map { index, tab in
            TabPage(id: index, entry: tab, isSelected: index == current)
        }
        if style is SidebarAdaptableTabViewStyle {
            var next = 0
            let rows: [SidebarRow] = entries.enumerated().map { offset, entry in
                defer { if !entry.isHeader { next += 1 } }
                return SidebarRow(id: offset, entry: entry, page: entry.isHeader ? nil : pages[next])
            }
            return AnyView(sidebar(rows, pages, choose))
        }
        #if os(macOS) || os(Windows)
        return AnyView(_TabPaneLayout(count: pages.count) {
            // Every page stays, so that it keeps its state.
            ZStack {
                ForEach(pages) { page in
                    page.entry.view._page(isActive: page.isSelected, keepsLifecycle: false)
                }
            }
            _TabStrip(pages: pages, current: current, choose: choose)
                .anchorPreference(key: _TabStripPlace.self, value: .bounds) { $0 }
        }
        .backgroundPreferenceValue(_TabStripPlace.self) { strip in
            GeometryReader { proxy in
                if let strip { _TabPane(strip: proxy[strip]) }
            }
        }
        ._standardSpacing())
        #else
        return AnyView(VStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(pages) { page in
                    page.entry.title
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(
                            _WithControlPalette { palette in
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(palette.segment.opacity(page.isSelected ? 1 : 0))
                            }
                        )
                        ._onPress { choose(page) }
                        ._accessibilityToggle(.tab, isOn: page.isSelected)
                }
            }
            .padding(2)
            .background(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(palette.track)
                }
            )
            // Every page stays, so that it keeps its state.
            ZStack {
                ForEach(pages) { page in
                    page.entry.view._page(isActive: page.isSelected, keepsLifecycle: false)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        })
        #endif
    }

    /// The tabs in a sidebar, under the headers of their sections, beside the page of the chosen one.
    private func sidebar(_ rows: [SidebarRow], _ pages: [TabPage], _ choose: @escaping (TabPage) -> Void) -> some View {
        HStack(spacing: 0) {
            VStack(spacing: 0) {
                ScrollView {
                    VStack(alignment: .leading, spacing: 2) {
                        if let header = parts.header { header.padding(.horizontal, 6).padding(.bottom, 4) }
                        ForEach(rows) { row in
                            if let page = row.page {
                                HStack(spacing: 0) {
                                    row.entry.decorated
                                    Spacer(minLength: 0)
                                    if let badge = row.entry.badge { badge.foregroundStyle(HierarchicalShapeStyle.secondary) }
                                }
                                .opacity(row.entry.isDisabled ? 0.4 : 1)
                                .padding(.horizontal, 8)
                                .frame(height: 24)
                                .background(RoundedRectangle(cornerRadius: 5)
                                    .fill(_ControlPalette(colorScheme).rowSelection.opacity(page.isSelected ? 1 : 0)))
                                ._onPress { choose(page) }
                                ._accessibilityToggle(.tab, isOn: page.isSelected)
                            } else {
                                row.entry.label.font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(HierarchicalShapeStyle.secondary)
                                    .padding(.horizontal, 6)
                                    .padding(.top, 10)
                            }
                        }
                        if let footer = parts.footer { footer.padding(.horizontal, 6).padding(.top, 4) }
                    }
                    .padding(8)
                }
                if let bar = parts.bottomBar { bar.frame(maxWidth: .infinity, alignment: .leading).padding(8) }
            }
            .frame(width: 200)
            Divider()
            ZStack {
                ForEach(pages) { page in page.entry.view._page(isActive: page.isSelected, keepsLifecycle: false) }
            }
            .environment(\._tabSidebarParts, _TabSidebarParts())
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

#if os(macOS) || os(Windows)
/// The page of the tabs of the Mac and the strip of titles over the top edge of their pane.
private struct _TabPaneLayout: Layout {
    let count: Int

    private static let page = EdgeInsets(top: 27, leading: 3, bottom: 3, trailing: 3)

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        let across = Self.page.leading + Self.page.trailing, down = Self.page.top + Self.page.bottom
        if let width = proposal.width, let height = proposal.height {
            return LayoutSize(width: max(across, width), height: max(down, height))
        }
        let own = subviews[0].sizeThatFits(ProposedLayoutSize(width: proposal.width.map { max(0, $0 - across) },
                                                              height: proposal.height.map { max(0, $0 - down) }))
        return LayoutSize(width: max(across, proposal.width ?? own.width + across),
                          height: max(down, proposal.height ?? own.height + down))
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        let room = ProposedLayoutSize(width: max(0, bounds.width - Self.page.leading - Self.page.trailing),
                                      height: max(0, bounds.height - Self.page.top - Self.page.bottom))
        // A page smaller than the pane is in its middle.
        subviews[0].place(at: LayoutPoint(x: bounds.minX + Self.page.leading + (room.width ?? 0) / 2,
                                          y: bounds.minY + Self.page.top + (room.height ?? 0) / 2),
                          anchor: .center, proposal: room)
        let strip = subviews[1].sizeThatFits(.unspecified).width
        // The control is 4 points wider than what it shows, and on a whole point.
        let left = ((bounds.width + 14 - (strip + 4)) / 2 + 0.5).rounded(.down) - 7 + 2
        subviews[1].place(at: LayoutPoint(x: bounds.minX + left, y: bounds.minY), proposal: .unspecified)
    }
}

/// The pane of the tabs, which does not go on under their titles.
private struct _TabPane: _RemoveGlobalActorIsolation, View {
    /// Where the strip of titles is.
    let strip: LayoutRect
    @Environment(\.colorScheme) private var colorScheme

    private struct Around: Shape {
        let strip: LayoutRect

        func path(in rect: LayoutRect) -> Path {
            var path = Path(rect)
            path.addRoundedRect(in: strip, cornerSize: LayoutSize(width: 5, height: 5))
            return path
        }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        RoundedRectangle(cornerRadius: 5).fill(isDark ? Color(white: 1, opacity: 0.03) : Color(white: 0, opacity: 0.03))
            .overlay {
                RoundedRectangle(cornerRadius: 5)
                    .strokeBorder(isDark ? Color(white: 1, opacity: 0.12) : Color(white: 0, opacity: 0.0445), lineWidth: 1)
            }
            .padding(.top, 10)
            .clipShape(Around(strip: strip), style: FillStyle(eoFill: true))
    }
}

private struct _TabStripPlace: PreferenceKey {
    static let defaultValue: Anchor<LayoutRect>? = nil

    static func reduce(value: inout Anchor<LayoutRect>?, nextValue: () -> Anchor<LayoutRect>?) {}
}

/// The titles of the tabs in one control, each as wide as its title and always of the regular size, as on the Mac.
private struct _TabStrip: _RemoveGlobalActorIsolation, View {
    let pages: [TabPage]
    let current: Int
    let choose: (TabPage) -> Void
    @State private var widths = Widths()

    /// How wide each tab is, found when they are placed and read when the control under them is drawn.
    final class Widths: @unchecked Sendable {
        var tabs: [Double] = []

        /// The segments that show them: the lines are in the last point of each tab, and the one selected goes over those
        /// around it.
        func shown(selected: Int) -> [Double] {
            var ends = tabs.indices.map { index in tabs[...index].reduce(0, +) - (index == selected ? -1 : 1) }
            ends[ends.count - 1] = tabs.reduce(0, +) + 1
            return ends.indices.map { ends[$0] - ($0 > 0 ? ends[$0 - 1] : 0) }
        }
    }

    private struct Line: Layout {
        let widths: Widths

        private func measure(_ tabs: LayoutSubviews.SubSequence) -> [Double] {
            tabs.enumerated().map { index, tab in
                // The first and the last hold the round ends.
                Double(tab.sizeThatFits(.unspecified).width.rounded(.up)) + 22 + (index == 0 ? 2 : 0) + (index == tabs.count - 1 ? 2 : 0)
            }
        }

        func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
            LayoutSize(width: measure(subviews.dropFirst()).reduce(0, +), height: 22)
        }

        func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
            let tabs = subviews.dropFirst()
            widths.tabs = measure(tabs)
            subviews[0].place(at: bounds.origin, proposal: ProposedLayoutSize(width: bounds.width, height: bounds.height))
            var x = bounds.minX
            for (tab, width) in zip(tabs, widths.tabs) {
                // The titles at the ends are in the middle of what the round ends leave.
                let start = x == bounds.minX ? 2.0 : 0, end = x + width >= bounds.maxX ? 2.0 : 0
                tab.place(at: LayoutPoint(x: x + start, y: bounds.minY),
                          proposal: ProposedLayoutSize(width: width - start - end, height: 22))
                x += width
            }
        }
    }

    var body: some View {
        let widths = widths
        Line(widths: widths) {
            _NativeControlBezel(RenderControl(.segmentedPicker, segments: max(1, pages.count), selectedSegment: current)) {
                $0.segmentWidths = widths.shown(selected: current)
            }
            ForEach(pages) { page in
                // The Mac shows only the title of a tab here.
                page.entry.title
                    .labelStyle(.titleOnly)
                    .font(.system(size: 13))
                    .lineLimit(1)
                    .fixedSize()
                    .offset(y: -1)
                    .modifier(_TabRoom())
                    ._onPress { choose(page) }
                    ._accessibilityToggle(.tab, isOn: page.isSelected)
            }
        }
        .compositingGroup()
    }
}

/// Takes the room it is offered, with its content in the middle, and is as wide as it when it is offered none.
private struct _TabRoom: _RemoveGlobalActorIsolation, ViewModifier {
    func body(content: Content) -> some View { content.frame(maxWidth: .infinity, maxHeight: .infinity) }
}
#endif

/// What a sidebar of tabs shows besides them.
struct _TabSidebarParts {
    var header: AnyView?
    var footer: AnyView?
    var bottomBar: AnyView?
}

private struct TabSidebarPartsKey: EnvironmentKey { static var defaultValue: _TabSidebarParts { _TabSidebarParts() } }

extension EnvironmentValues {
    var _tabSidebarParts: _TabSidebarParts {
        get { self[TabSidebarPartsKey.self] }
        set { self[TabSidebarPartsKey.self] = newValue }
    }

    /// Where the tabs are, which only touch screens tell (`SwiftUI.EnvironmentValues.tabBarPlacement`).
    public var tabBarPlacement: TabBarPlacement? { nil }

    /// Whether the bar of the tabs shows their sections, which only touch screens do
    /// (`SwiftUI.EnvironmentValues.isTabBarShowingSections`).
    public var isTabBarShowingSections: Bool { false }
}

nonisolated extension View {
    /// Shows a view over the tabs of a sidebar, which scrolls with them (`SwiftUI.View.tabViewSidebarHeader(content:)`).
    nonisolated public func tabViewSidebarHeader<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let view = AnyView(content())
        return transformEnvironment(\._tabSidebarParts) { $0.header = view }
    }

    /// The same under the tabs (`SwiftUI.View.tabViewSidebarFooter(content:)`).
    nonisolated public func tabViewSidebarFooter<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let view = AnyView(content())
        return transformEnvironment(\._tabSidebarParts) { $0.footer = view }
    }

    /// Shows a view at the bottom of the sidebar, where it stays (`SwiftUI.View.tabViewSidebarBottomBar(content:)`).
    nonisolated public func tabViewSidebarBottomBar<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        let view = AnyView(content())
        return transformEnvironment(\._tabSidebarParts) { $0.bottomBar = view }
    }
}

private struct SidebarRow: Identifiable {
    let id: Int
    let entry: TabEntry
    let page: TabPage?
}

extension TabView where SelectionValue == Int {
    public init(@ViewBuilder content: () -> Content) {
        self.selection = nil
        self.content = content()
    }
}

public struct TabItemKey: PreferenceKey {
    public static let defaultValue: String = ""

    public static func reduce(value: inout String, nextValue: () -> String) {
        let next = nextValue()
        if !next.isEmpty {
            value = next
        }
    }
}

nonisolated extension View {
    /// Sets the tab items for this view within a `TabView` (`SwiftUI.View.tabItem`).
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> ModifiedContent<Self, _TabItemModifier> {
        modifier(_TabItemModifier(label: AnyView(label())))
    }
}

/// Carries the label of a tab for the `TabView` to read.
public struct _TabItemModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let label: AnyView

    public func body(content: Content) -> some View {
        content
    }
}

struct TabEntry {
    var label: AnyView
    var tag: AnyHashable?
    var view: AnyView
    var customizationID: String?
    var badge: Text?
    var isHidden = false
    var isDisabled = false
    var isHeader = false
    var decorations: [(AnyView) -> AnyView] = []

    var decorated: AnyView { decorations.reduce(label) { $1($0) } }

    /// The label with its badge, dimmed when it cannot be chosen.
    @MainActor @ViewBuilder var title: some View {
        HStack(spacing: 4) {
            decorated
            if let badge {
                badge.font(.system(size: 10, weight: .medium)).foregroundColor(.white)
                    .padding(.horizontal, 5)
                    .background(Capsule().fill(Color.red))
            }
        }
        .opacity(isDisabled ? 0.4 : 1)
    }
}

private struct TabPage: Identifiable {
    let id: Int
    let entry: TabEntry
    let isSelected: Bool
}

/// The views of `content` that are one tab each, with what their modifiers say of them.
private func tabEntries(of content: Any) -> [TabEntry] {
    if let source = content as? any _TabSource {
        return source.specs.map {
            TabEntry(label: $0.label, tag: $0.tag, view: $0.content ?? AnyView(EmptyView()),
                     customizationID: $0.customizationID, badge: $0.badge, isHidden: $0.isHidden,
                     isDisabled: $0.isDisabled, isHeader: $0.isHeader, decorations: $0.decorations)
        }
    }
    return listedViews(of: content).enumerated().map { index, listed in
        let label = modifiers(of: listed.view).lazy.compactMap { ($0 as? _TabItemModifier)?.label }.first
        return TabEntry(label: label ?? AnyView(Text("Tab \(index + 1)")), tag: listed.tag, view: AnyView(listed.view))
    }
}
