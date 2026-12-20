import Foundation
@_spi(Host) import AtomicCore

/// A container that presents rows of data arranged in a single column (`SwiftUI.List`).
///
/// With a selection, the rows are the views written in its content, one by one, with `ForEach` or in a `Section`; a
/// row is chosen by the value of its `tag`, or else by the identifier its `ForEach` gave it.
public struct List<Content: View>: View {
    public let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var colorScheme
    @State private var viewport = ScrollGeometry()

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
                _ListRows(content: content, selection: selection, scroll: proxy, viewport: viewport)
            }
            ._observeScrollViewport { next in
                if shouldUpdateVirtualViewport(from: viewport, to: next) {
                    viewport = next
                }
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
    let makeView: () -> any View
    let move: ListRowMove?
}

private final class ListMoveGroup {
    let token: Int
    let indices: [AnyHashable: Int]
    let perform: (IndexSet, Int) -> Void

    init(token: Int, indices: [AnyHashable: Int], perform: @escaping (IndexSet, Int) -> Void) {
        self.token = token
        self.indices = indices
        self.perform = perform
    }
}

private struct ListRowMove {
    let group: ListMoveGroup
    let source: AnyHashable
}

extension ForEach {
    /// Lets a list reorder this collection. Destination offsets use the collection's order before the move.
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> Self {
        var result = self
        result._moveRows = action
        return result
    }
}

private struct ListRowSource {
    let key: AnyHashable
    let tag: AnyHashable?
    let makeView: () -> any View
}

private protocol _ListForEach {
    var listRowSources: [ListRowSource]? { get }
    var listMoveAction: ((IndexSet, Int) -> Void)? { get }
}

extension ForEach: _ListForEach {
    fileprivate var listMoveAction: ((IndexSet, Int) -> Void)? { _moveRows }

    fileprivate var listRowSources: [ListRowSource]? {
        // Containers can expand to more than one row per element. Use the usual flattening path for them.
        guard !(Content.self is any _SectionView.Type), !(Content.self is any _ViewSequence.Type),
              !(Content.self is any _OptionalListRow.Type) else { return nil }
        let needsTags = hasExplicitListTag(Content.self)
        return data.enumerated().map { offset, element in
            let key = idGenerator.map { AnyHashable(element[keyPath: $0]) } ?? AnyHashable(offset)
            if needsTags {
                let view = content(element)
                return ListRowSource(key: key, tag: listTag(of: view) ?? key, makeView: { view })
            }
            return ListRowSource(key: key, tag: key, makeView: { content(element) })
        }
    }
}

private protocol _OptionalListRow {}
extension Optional: _OptionalListRow {}

private protocol _SectionView {
    var _parts: (header: Any, content: Any, footer: Any) { get }
}

extension Section: _SectionView {
    fileprivate var _parts: (header: Any, content: Any, footer: Any) { (header, content, footer) }
}

/// Headers and footers are indexed along with rows. A data row keeps its factory until the viewport needs it.
private func listRows(of content: Any) -> (rows: [ListRow], usesRowStyling: Bool) {
    var rows: [ListRow] = []
    var seen: [ListRow.ID: Int] = [:]
    var usesRowStyling = false
    var group = 0

    func add(_ makeView: @escaping () -> any View, tag: AnyHashable?, as kind: ListRow.Kind, move: ListRowMove? = nil) {
        let key = ListRow.ID(kind: kind, tag: tag, occurrence: 0)
        let occurrence = seen[key, default: 0]
        seen[key] = occurrence + 1
        rows.append(ListRow(id: ListRow.ID(kind: kind, tag: tag, occurrence: occurrence), makeView: makeView, move: move))
    }

    func visit(_ value: Any, inheritedTag: AnyHashable? = nil, kind: ListRow.Kind = .row) {
        if let collection = value as? any _ListForEach, kind == .row, let sources = collection.listRowSources {
            let action = collection.listMoveAction
            let moveGroup: ListMoveGroup? = action.map { perform in
                let indices = Dictionary(
                    sources.enumerated().map { ($0.element.key, $0.offset) },
                    uniquingKeysWith: { first, _ in first }
                )
                return ListMoveGroup(token: group, indices: indices, perform: perform)
            }
            group += 1
            for source in sources {
                let move = moveGroup.map { ListRowMove(group: $0, source: source.key) }
                add(source.makeView, tag: source.tag ?? inheritedTag, as: kind, move: move)
            }
        } else if let sequence = value as? any _ViewSequence {
            for element in sequence._sequence() { visit(element.view, inheritedTag: element.id ?? inheritedTag, kind: kind) }
        } else if let section = value as? any _SectionView, kind == .row {
            usesRowStyling = true
            let parts = section._parts
            visit(parts.header, kind: .header)
            visit(parts.content)
            visit(parts.footer, kind: .footer)
        } else if value is any _OptionalListRow {
            if let wrapped = Mirror(reflecting: value).children.first?.value {
                visit(wrapped, inheritedTag: inheritedTag, kind: kind)
            }
        } else if let view = value as? any View, !(value is EmptyView) {
            if !_ListRowDecoration(of: view).isEmpty { usesRowStyling = true }
            add({ view }, tag: kind == .row ? listTag(of: view) ?? inheritedTag : nil, as: kind)
        }
    }

    visit(content)
    return (rows, usesRowStyling)
}

/// The rows of a list, which take its whole width.
public struct _ListRows<Content: View>: View {
    let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.listStyle) private var style
    let scroll: ScrollViewProxy
    let viewport: ScrollGeometry
    @State private var cursor = RowSelectionCursor()
    @State private var listIdentity = UUID()

    public var body: some View {
        let listed = listRows(of: content)
        let all = selection == nil ? [] : listed.rows.filter { $0.id.kind == .row }.compactMap(\.id.tag)
        let insets: EdgeInsets
        switch style {
        case is PlainListStyle, is BorderedListStyle:
            insets = EdgeInsets(top: 0, leading: 8, bottom: 0, trailing: 8)
        case is SidebarListStyle:
            insets = EdgeInsets(top: 6, leading: 8, bottom: 6, trailing: 8)
        default:
            insets = EdgeInsets(top: 10, leading: 16, bottom: 10, trailing: 16)
        }
        return VirtualRows(rows: listed.rows, viewport: viewport, topInset: insets.top,
                           id: { $0.id }, scrollID: { $0.id.tag }) { row, index in
            let value = row.makeView()
            let decoration = _ListRowDecoration(of: value)
            if selection == nil, !listed.usesRowStyling, decoration.isEmpty, row.move == nil {
                VStack(spacing: 0) {
                    if index > 0 { Divider() }
                    AnyView(value)
                        .padding(.vertical, 3.5)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            } else {
                styledRow(row, view: AnyView(value), decoration: decoration, all: all)
                    .padding(.bottom, index + 1 < listed.rows.count ? 2 : 0)
            }
        }
        ._rowSelectionKeys(selection, rows: all, cursor: $cursor, scroll: scroll)
        .padding(insets)
        .frame(maxWidth: .infinity, alignment: .leading)
        .overlay {
            if style is BorderedListStyle {
                Rectangle().stroke(_ControlPalette(scheme).fieldBorder, lineWidth: 1)
            }
        }
    }

    @ViewBuilder private func styledRow(_ row: ListRow, view: AnyView, decoration: _ListRowDecoration,
                                        all: [AnyHashable]) -> some View {
        if row.id.kind != .row {
            view.font(.system(size: 11, weight: .bold))
                .foregroundColor(_ControlPalette(scheme).secondaryText)
                .padding(.horizontal, 6)
                .padding(.vertical, 3)
        } else {
            HStack(spacing: 0) {
                HStack(spacing: 6) {
                    view
                    if let badge = decoration.badge {
                        Spacer(minLength: 0)
                        badge.foregroundColor(_ControlPalette(scheme).secondaryText)
                    }
                }
                .padding(decoration.insets ?? EdgeInsets(top: 3, leading: 6, bottom: 3, trailing: 6))
                .frame(maxWidth: .infinity, alignment: .leading)
                ._onPress {
                    if let selection, let tag = row.id.tag { cursor.click(tag, in: all, selection: selection) }
                }

                if let move = row.move {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 24)
                        .accessibilityLabel("Reorder row")
                        ._onDragSource { _DragPayload(items: [ListDrag(list: listIdentity, group: move.group.token, source: move.source)]) }
                        ._pointerCursor(.openHand)
                }
            }
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(_ControlPalette(scheme).rowSelection.opacity(
                        row.id.tag.map { selection?.isSelected($0) ?? false } == true ? 1 : 0))
            )
            .background(decoration.background ?? AnyView(EmptyView()))
            .swipeable(decoration)
            .overlay {
                if let move = row.move { ListDropZones(list: listIdentity, move: move) }
            }
        }
    }
}

private struct ListDrag {
    let list: UUID
    let group: Int
    let source: AnyHashable
}

private struct ListDropZones: View {
    let list: UUID
    let move: ListRowMove
    @State private var marker: Edge?

    var body: some View {
        VStack(spacing: 0) {
            zone(.top)
            zone(.bottom)
        }
    }

    private func destination(_ payload: _DragPayload, edge: Edge) -> (source: Int, offset: Int)? {
        guard let drag = payload.items.first as? ListDrag, drag.list == list, drag.group == move.group.token,
              let source = move.group.indices[drag.source], let target = move.group.indices[move.source] else { return nil }
        let offset = target + (edge == .bottom ? 1 : 0)
        guard offset != source, offset != source + 1 else { return nil }
        return (source, offset)
    }

    private func zone(_ edge: Edge) -> some View {
        Color.clear
            .overlay {
                if marker == edge {
                    VStack(spacing: 0) {
                        if edge == .bottom { Spacer(minLength: 0) }
                        Color.accentColor.frame(height: 2)
                        if edge == .top { Spacer(minLength: 0) }
                    }
                }
            }
            ._onDropTarget(_DropTarget(
                types: [],
                accepts: { destination($0, edge: edge) != nil },
                targeted: { active in
                    if active { marker = edge }
                    else if marker == edge { marker = nil }
                },
                moved: { _ in },
                perform: { payload, _ in
                    guard let result = destination(payload, edge: edge) else { return false }
                    move.group.perform(IndexSet(integer: result.source), result.offset)
                    return true
                }))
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
