import AtomicCore

/// A view that switches between multiple child views using interactive user interface elements (`SwiftUI.TabView`).
///
/// The tabs are the views written in its content, one by one or with `ForEach`; a `tabItem` inside the body of another
/// view is not seen.
public struct TabView<SelectionValue: Hashable, Content: View>: View {
    public let selection: Binding<SelectionValue>?
    public let content: Content

    /// The tab chosen when there is no selection to follow.
    @State private var chosen = 0

    public init(
        selection: Binding<SelectionValue>? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.selection = selection
        self.content = content()
    }

    public var body: some View {
        let tabs = tabEntries(of: content)
        let current: Int = if let selection {
            tabs.firstIndex { $0.tag == AnyHashable(selection.wrappedValue) } ?? 0
        } else {
            min(chosen, max(0, tabs.count - 1))
        }
        let pages = tabs.enumerated().map { index, tab in
            TabPage(id: index, entry: tab, isSelected: index == current)
        }
        return VStack(spacing: 8) {
            HStack(spacing: 2) {
                ForEach(pages) { page in
                    page.entry.label
                        .padding(.horizontal, 10)
                        .padding(.vertical, 3)
                        .background(
                            _WithControlPalette { palette in
                                RoundedRectangle(cornerRadius: 5)
                                    .fill(palette.segment.opacity(page.isSelected ? 1 : 0))
                            }
                        )
                        ._onPress {
                            chosen = page.id
                            if let selection, let value = page.entry.tag?.base as? SelectionValue {
                                selection.wrappedValue = value
                            }
                        }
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
        }
    }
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
}

private struct TabPage: Identifiable {
    let id: Int
    let entry: TabEntry
    let isSelected: Bool
}

/// The views of `content` that are one tab each, with what their modifiers say of them.
private func tabEntries(of content: Any) -> [TabEntry] {
    listedViews(of: content).enumerated().map { index, listed in
        let label = modifiers(of: listed.view).lazy.compactMap { ($0 as? _TabItemModifier)?.label }.first
        return TabEntry(label: label ?? AnyView(Text("Tab \(index + 1)")), tag: listed.tag, view: AnyView(listed.view))
    }
}
