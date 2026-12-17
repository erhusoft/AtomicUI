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
                            RoundedRectangle(cornerRadius: 5)
                                .fill(Color(white: 1, opacity: page.isSelected ? 1 : 0))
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
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(white: 0.90))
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
    var entries: [TabEntry] = []
    // Walked without recursion, keeping the order of the tabs.
    var pending: [(value: Any, tag: AnyHashable?)] = [(content, nil)]
    while let (value, tag) = pending.popLast() {
        if let many = value as? any _TabSequence {
            pending.append(contentsOf: many._tabViews().reversed().map { ($0.view, $0.id) })
            continue
        }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            if let wrapped = mirror.children.first?.value {
                pending.append((wrapped, tag))
            }
            continue
        }
        guard let view = value as? any View else { continue }
        // The modifiers around the view, from the outside in.
        var label: AnyView?
        var own: AnyHashable?
        var current: Any = view
        while let modified = current as? any _ModifiedView {
            if let item = modified._modifier as? _TabItemModifier {
                label = label ?? item.label
            }
            if let tagged = modified._modifier as? any _TagProviding {
                own = own ?? tagged._tagValue
            }
            current = modified._content
        }
        entries.append(TabEntry(
            label: label ?? AnyView(Text("Tab \(entries.count + 1)")), tag: own ?? tag, view: AnyView(view)))
    }
    return entries
}

/// Content that stands for several tabs.
private protocol _TabSequence {
    func _tabViews() -> [(view: Any, id: AnyHashable?)]
}

extension TupleView: _TabSequence {
    fileprivate func _tabViews() -> [(view: Any, id: AnyHashable?)] {
        Mirror(reflecting: value).children.map { ($0.value, nil) }
    }
}

extension ForEach: _TabSequence {
    fileprivate func _tabViews() -> [(view: Any, id: AnyHashable?)] {
        data.map { element in (content(element), idGenerator.map { AnyHashable(element[keyPath: $0]) }) }
    }
}

private protocol _ModifiedView {
    var _modifier: Any { get }
    var _content: Any { get }
}

extension ModifiedContent: _ModifiedView {
    fileprivate var _modifier: Any { modifier }
    fileprivate var _content: Any { content }
}

private protocol _TagProviding {
    var _tagValue: AnyHashable { get }
}

extension _TagTraitWritingModifier: _TagProviding {
    fileprivate var _tagValue: AnyHashable { AnyHashable(tag) }
}
