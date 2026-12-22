@_spi(Host) import AtomicCore
#if os(macOS)
import AtomicRender
#endif

/// A view that switches between multiple child views using interactive user interface elements (`SwiftUI.TabView`).
///
/// The tabs are the views written in its content, one by one or with `ForEach`; a `tabItem` inside the body of another
/// view is not seen.
public struct TabView<SelectionValue: Hashable, Content: View>: View {
    public let selection: Binding<SelectionValue>?
    public let content: Content

    /// The tab chosen when there is no selection to follow.
    @State private var chosen = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlSize) private var controlSize
    @Environment(\.tabViewStyle) private var style
    @Environment(\._tabCustomization) private var customization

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
        #if os(macOS)
        let dark = colorScheme == .dark
        let paneFill = dark ? Color(white: 1, opacity: 0.04) : Color(white: 0, opacity: 0.03)
        let paneBorder = dark ? Color(white: 1, opacity: 0.10) : Color(white: 0, opacity: 0.075)
        let tabHeight = controlSize.segmentedMetrics.height
        return AnyView(ZStack(alignment: .top) {
            // Content pane sits below the midline of the top tab strip, matching macOS NSTabView.
            ZStack {
                ForEach(pages) { page in
                    page.entry.view._page(isActive: page.isSelected)
                }
            }
            .padding(.top, tabHeight / 2 - 2)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
            .background(RoundedRectangle(cornerRadius: 6).fill(paneFill))
            .overlay(RoundedRectangle(cornerRadius: 5.5).stroke(paneBorder, lineWidth: 1).padding(0.5))
            .padding(.top, tabHeight / 2 - 1)

            // Native segmented tab strip straddling the top border of the pane.
            HStack(spacing: 0) {
                ForEach(pages) { page in
                    // The Mac shows only the title of a tab here.
                    page.entry.title
                        .labelStyle(.titleOnly)
                        .font(.system(size: controlSize.segmentedMetrics.fontSize))
                        .padding(.horizontal, 16)
                        .frame(minWidth: 60, minHeight: tabHeight)
                        ._onPress { choose(page) }
                }
            }
            .frame(height: tabHeight)
            .background(
                ZStack {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(dark ? Color(white: 0.165) : Color(white: 0.96))
                    _NativeControlBezel(RenderControl(
                        .segmentedPicker, size: controlSize.renderSize,
                        segments: max(1, pages.count), selectedSegment: current))
                }
            )
        })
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
                    page.entry.view._page(isActive: page.isSelected)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        })
        #endif
    }

    /// The tabs in a sidebar, under the headers of their sections, beside the page of the chosen one.
    private func sidebar(_ rows: [SidebarRow], _ pages: [TabPage], _ choose: @escaping (TabPage) -> Void) -> some View {
        HStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 2) {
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
                        } else {
                            row.entry.label.font(.system(size: 11, weight: .semibold))
                                .foregroundStyle(HierarchicalShapeStyle.secondary)
                                .padding(.horizontal, 6)
                                .padding(.top, 10)
                        }
                    }
                }
                .padding(8)
            }
            .frame(width: 200)
            Divider()
            ZStack {
                ForEach(pages) { page in page.entry.view._page(isActive: page.isSelected) }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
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

extension View {
    /// Sets the tab items for this view within a `TabView` (`SwiftUI.View.tabItem`).
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> ModifiedContent<Self, _TabItemModifier> {
        modifier(_TabItemModifier(label: AnyView(label())))
    }
}

/// Carries the label of a tab for the `TabView` to read.
public struct _TabItemModifier: ViewModifier {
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
