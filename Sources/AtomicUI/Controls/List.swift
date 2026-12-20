import AtomicCore

/// A container that presents rows of data arranged in a single column (`SwiftUI.List`).
///
/// With a selection, the rows are the views written in its content, one by one, with `ForEach` or in a `Section`; a
/// row is chosen by the value of its `tag`, or else by the identifier its `ForEach` gave it.
public struct List<Content: View>: View {
    public let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var colorScheme

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
        self.selection = nil
    }

    /// A list where one row can be chosen.
    public init<SelectionValue: Hashable>(
        selection: Binding<SelectionValue?>?,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.selection = selection.map { _ListSelection(one: $0) }
    }

    /// A list where several rows can be chosen: Command adds or removes one, Shift takes all up to it.
    public init<SelectionValue: Hashable>(
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder content: () -> Content
    ) {
        self.content = content()
        self.selection = selection.map { _ListSelection(several: $0) }
    }

    /// A scrolling column of rows from the top, aligned to the leading edge, on the macOS control background.
    public var body: some View {
        let background = colorScheme == .dark ? Color(white: 30.0 / 255.0) : Color.white
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                _ListRows(content: content, selection: selection, scroll: proxy)
            }
        }
        .background(background)
    }
}

extension List {
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init { ForEach(data, id: id, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View, SelectionValue: Hashable>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View, SelectionValue: Hashable>(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \Data.Element.id, rowContent: rowContent)
    }

    public init<Data: RandomAccessCollection, RowContent: View, SelectionValue: Hashable>(
        _ data: Data,
        selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \Data.Element.id, selection: selection, rowContent: rowContent)
    }

    public init<Data: RandomAccessCollection, RowContent: View, SelectionValue: Hashable>(
        _ data: Data,
        selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \Data.Element.id, selection: selection, rowContent: rowContent)
    }
}

/// The modifier keys held during the last pointer event, which a selection reads.
@MainActor enum PointerModifiers {
    static var current: EventModifiers = []
}

/// What a list does with its selection, whatever the type of the values.
struct _ListSelection {
    let isSelected: (AnyHashable) -> Bool
    /// Chooses a row. The values of all rows, in order, serve to take a range; the anchor is where it starts.
    let choose: (AnyHashable, [AnyHashable], AnyHashable?, EventModifiers) -> Void

    init<Value: Hashable>(one: Binding<Value?>) {
        isSelected = { tag in
            (tag.base as? Value).map { one.wrappedValue == $0 } ?? false
        }
        choose = { tag, _, _, _ in
            if let value = tag.base as? Value {
                one.wrappedValue = value
            }
        }
    }

    init<Value: Hashable>(several: Binding<Set<Value>>) {
        isSelected = { tag in
            (tag.base as? Value).map { several.wrappedValue.contains($0) } ?? false
        }
        choose = { tag, all, anchor, modifiers in
            guard let value = tag.base as? Value else { return }
            if modifiers.contains(.command) {
                several.wrappedValue.formSymmetricDifference([value])
            } else if modifiers.contains(.shift), let from = anchor.flatMap({ all.firstIndex(of: $0) }), let to = all.firstIndex(of: tag) {
                several.wrappedValue = Set(all[min(from, to)...max(from, to)].compactMap { $0.base as? Value })
            } else {
                several.wrappedValue = [value]
            }
        }
    }
}

struct RowSelectionCursor {
    private var anchor: AnyHashable?
    private var lead: AnyHashable?

    mutating func click(_ tag: AnyHashable, in rows: [AnyHashable], selection: _ListSelection) {
        let modifiers = MainActor.assumeIsolated { PointerModifiers.current }
        if !modifiers.contains(.shift) || modifiers.contains(.command) {
            anchor = tag
        } else if anchor.map(rows.contains) != true {
            anchor = lead.flatMap { rows.contains($0) ? $0 : nil }
                ?? rows.first(where: selection.isSelected) ?? tag
        }
        lead = tag
        selection.choose(tag, rows, anchor, modifiers)
    }

    mutating func move(_ step: Int, in rows: [AnyHashable], selection: _ListSelection) -> AnyHashable? {
        guard !rows.isEmpty else { return nil }
        let current = lead.flatMap { selection.isSelected($0) ? rows.firstIndex(of: $0) : nil }
            ?? rows.firstIndex(where: selection.isSelected)
        let next = current.map { min(rows.count - 1, max(0, $0 + step)) }
            ?? (step > 0 ? 0 : rows.count - 1)
        let tag = rows[next]
        selection.choose(tag, rows, nil, [])
        anchor = tag
        lead = tag
        return tag
    }
}

private struct RowSelectionKeys: ViewModifier {
    let selection: _ListSelection?
    let rows: [AnyHashable]
    @Binding var cursor: RowSelectionCursor
    let scroll: ScrollViewProxy
    @State private var focused = false

    func body(content: Content) -> some View {
        content
            ._focusable(selection != nil && !rows.isEmpty) { focused = $0 }
            .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                guard focused, let selection, press.modifiers.isEmpty,
                      let tag = cursor.move(press.key == .downArrow ? 1 : -1, in: rows, selection: selection)
                else { return .ignored }
                scroll.scrollTo(tag)
                return .handled
            }
    }
}

extension View {
    func _rowSelectionKeys(_ selection: _ListSelection?, rows: [AnyHashable],
                           cursor: Binding<RowSelectionCursor>, scroll: ScrollViewProxy) -> some View {
        modifier(RowSelectionKeys(selection: selection, rows: rows, cursor: cursor, scroll: scroll))
    }
}

private struct ListRow: Identifiable {
    enum Kind: Hashable { case row, header, footer }

    struct ID: Hashable {
        let kind: Kind
        let tag: AnyHashable?
        /// Tells apart the rows that have no tag or share one.
        let occurrence: Int
    }

    let id: ID
    let view: AnyView
    /// What the row's own modifiers ask of the list.
    let decoration: _ListRowDecoration
}

private protocol _SectionView {
    var _parts: (header: Any, content: Any, footer: Any) { get }
}

extension Section: _SectionView {
    fileprivate var _parts: (header: Any, content: Any, footer: Any) { (header, content, footer) }
}

/// The rows of `content`, with the headers and footers of its sections.
private func listRows(of content: Any) -> (rows: [ListRow], hasSections: Bool) {
    var rows: [ListRow] = []
    var seen: [ListRow.ID: Int] = [:]
    var hasSections = false
    func add(_ view: any View, tag: AnyHashable?, as kind: ListRow.Kind) {
        let key = ListRow.ID(kind: kind, tag: tag, occurrence: 0)
        let occurrence = seen[key, default: 0]
        seen[key] = occurrence + 1
        rows.append(ListRow(id: ListRow.ID(kind: kind, tag: tag, occurrence: occurrence), view: AnyView(view),
                            decoration: _ListRowDecoration(of: view)))
    }
    for (view, tag) in listedViews(of: content) {
        guard let section = view as? any _SectionView else {
            add(view, tag: tag, as: .row)
            continue
        }
        hasSections = true
        let parts = section._parts
        for header in listedViews(of: parts.header) { add(header.view, tag: nil, as: .header) }
        for row in listedViews(of: parts.content) { add(row.view, tag: row.tag, as: .row) }
        for footer in listedViews(of: parts.footer) { add(footer.view, tag: nil, as: .footer) }
    }
    return (rows, hasSections)
}

/// The rows of a list, which take its whole width.
public struct _ListRows<Content: View>: View {
    let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.listStyle) private var style
    let scroll: ScrollViewProxy
    @State private var cursor = RowSelectionCursor()

    public var body: some View {
        let listed = listRows(of: content)
        let insets: EdgeInsets
        switch style {
        case is PlainListStyle, is BorderedListStyle:
            insets = EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        case is SidebarListStyle:
            insets = EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
        default:
            insets = EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        }
        return VStack(alignment: .leading, spacing: 0) {
            if selection == nil && !listed.hasSections && listed.rows.allSatisfy(\.decoration.isEmpty) {
                ForEach(Array(listed.rows.enumerated()), id: \.offset) { index, row in
                    if index > 0 {
                        Divider()
                    }
                    row.view
                        .padding(.vertical, 3.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                rows(listed.rows)
            }
        }
        .padding(insets)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            if style is BorderedListStyle {
                Rectangle().stroke(_ControlPalette(scheme).fieldBorder, lineWidth: 1)
            }
        }
    }

    private func rows(_ rows: [ListRow]) -> some View {
        let all = rows.filter { $0.id.kind == .row }.compactMap(\.id.tag)
        let selection = selection
        let cursor = $cursor
        return VStack(alignment: .leading, spacing: 2) {
            ForEach(rows) { row in
                if row.id.kind != .row {
                    row.view
                        .font(.system(size: 11, weight: .bold))
                        .foregroundColor(_ControlPalette(scheme).secondaryText)
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                } else {
                    HStack(spacing: 6) {
                        row.view
                        if let badge = row.decoration.badge {
                            Spacer(minLength: 0)
                            badge.foregroundColor(_ControlPalette(scheme).secondaryText)
                        }
                    }
                        .padding(row.decoration.insets ?? EdgeInsets(top: 3, leading: 6, bottom: 3, trailing: 6))
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 5)
                                .fill(_ControlPalette(scheme).rowSelection.opacity(
                                    row.id.tag.map { selection?.isSelected($0) ?? false } == true ? 1 : 0))
                        )
                        .background(row.decoration.background ?? AnyView(EmptyView()))
                        ._onPress {
                            guard let selection, let tag = row.id.tag else { return }
                            cursor.wrappedValue.click(tag, in: all, selection: selection)
                        }
                        ._scrollTarget(row.id.tag)
                        .swipeable(row.decoration)
                }
            }
        }
        ._rowSelectionKeys(selection, rows: all, cursor: cursor, scroll: scroll)
    }
}

private extension View {
    /// The row inside a `_SwipeRow` when its modifiers gave it swipe actions.
    @ViewBuilder func swipeable(_ decoration: _ListRowDecoration) -> some View {
        if decoration.hasSwipeActions {
            _SwipeRow(content: self, leading: decoration.leadingActions ?? [], trailing: decoration.trailingActions ?? [])
        } else {
            self
        }
    }
}
