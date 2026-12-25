import Foundation
@_spi(Host) import AtomicCore

/// A container that presents rows of data arranged in a single column (`SwiftUI.List`).
///
/// With a selection, the rows are the views written in its content, one by one, with `ForEach` or in a `Section`; a
/// row is chosen by the value of its `tag`, or else by the identifier its `ForEach` gave it.
public struct List<SelectionValue: Hashable, Content: View>: _RemoveGlobalActorIsolation, View {
    public let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._scrollContentBackground) private var backgroundVisibility
    @Environment(\.listStyle) private var style
    @Environment(\._listSettings) private var settings
    @Environment(\._isInSidebar) private var isInSidebar
    @Environment(\.sidebarRowSize) private var sidebarRows
    @State private var viewport = ScrollGeometry()
    /// Where the rows end, and the place that a row after them would have among those marked every other one.
    @State private var end = _ListRowsEnd()

    /// A list where one row can be chosen.
    public init(selection: Binding<SelectionValue?>?, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.selection = selection.map { _ListSelection(one: $0) }
    }

    /// A list where one row is always chosen.
    @_disfavoredOverload
    public init(selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.selection = _ListSelection(one: Binding<SelectionValue?>(
            get: { selection.wrappedValue }, set: { if let value = $0 { selection.wrappedValue = value } }))
    }

    /// A list where several rows can be chosen: Command adds or removes one, Shift takes all up to it.
    public init(selection: Binding<Set<SelectionValue>>?, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.selection = selection.map { _ListSelection(several: $0) }
    }

    @State private var ends = ListEnds()
    @Environment(\._isInMenu) private var isInMenu

    @ViewBuilder public var body: some View {
        if !isInMenu { list._expanding() }
    }

    /// A scrolling column of rows from the top, aligned to the leading edge, on the macOS control background.
    private var list: some View {
        let metrics = _ListMetrics(style, isInSidebar: isInSidebar, sidebarRows: sidebarRows)
        let dark = colorScheme == .dark
        // The side of a window draws its own background.
        let background = metrics.isSidebar ? (isInSidebar ? .clear : _ListMetrics.sidebarSurface(isDark: dark))
            : dark ? Color(white: 30.0 / 255.0) : Color.white
        let alternates = settings.alternatesBackgrounds ?? (style as? any _AlternatingListStyle)?.alternatesRowBackgrounds ?? false
        let isBordered = style is BorderedListStyle
        return ScrollViewReader { proxy in
            ScrollView(.vertical) {
                _ListRows(content: content, selection: selection, scroll: proxy, viewport: viewport, ends: ends) { end = $0 }
            }
            .background(alignment: .top) {
                if alternates, end.height > 0 {
                    _EmptyStripes(firstIndex: end.position,
                                  height: metrics.rowHeight, inset: metrics.selectionInset, radius: metrics.radius)
                        .fill(_RowSelection.stripe(colorScheme))
                        .padding(.top, end.height)
                }
            }
            .background { ListDropRoom(ends: ends, top: metrics.top) }
            ._observeScrollViewport { next in
                if shouldUpdateVirtualViewport(from: viewport, to: next) {
                    viewport = next
                }
            }
        }
        .transformEnvironment(\._scrollSettings) { $0.wheelLine = metrics.rowHeight }
        .padding(isBordered ? 1 : 0)
        .background(backgroundVisibility == .hidden ? .clear : background)
        .overlay {
            if isBordered { Rectangle().strokeBorder(dark ? Color(white: 0.36) : Color(white: 0.753), lineWidth: 1) }
        }
    }
}

extension List where SelectionValue == Never {
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
        self.selection = nil
    }
}

extension List {
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \.id, selection: selection, rowContent: rowContent)
    }

    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == OutlineGroup<Data, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Data, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, selection: selection, rowContent: rowContent)
    }

    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Content == OutlineGroup<Binding<Data>, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Binding<Data>, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, selection: selection, rowContent: rowContent)
    }

    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<RowContent, Data>> {
        self.init(selection: selection) { ForEach(data, id: id, editActions: editActions, content: rowContent) }
    }

    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<RowContent, Data>> {
        self.init(data, id: \.id, editActions: editActions, selection: selection, rowContent: rowContent)
    }

    /// One row for each number of a range that does not change.
    public init<RowContent: View>(
        _ data: Range<Int>, selection: Binding<Set<SelectionValue>>?,
        @ViewBuilder rowContent: @escaping (Int) -> RowContent
    ) where Content == ForEach<Range<Int>, Int, RowContent> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
}

extension List {
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \.id, selection: selection, rowContent: rowContent)
    }

    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == OutlineGroup<Data, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Data, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, selection: selection, rowContent: rowContent)
    }

    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Content == OutlineGroup<Binding<Data>, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Binding<Data>, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, selection: selection, rowContent: rowContent)
    }

    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<RowContent, Data>> {
        self.init(selection: selection) { ForEach(data, id: id, editActions: editActions, content: rowContent) }
    }

    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<RowContent, Data>> {
        self.init(data, id: \.id, editActions: editActions, selection: selection, rowContent: rowContent)
    }

    /// One row for each number of a range that does not change.
    public init<RowContent: View>(
        _ data: Range<Int>, selection: Binding<SelectionValue?>?,
        @ViewBuilder rowContent: @escaping (Int) -> RowContent
    ) where Content == ForEach<Range<Int>, Int, RowContent> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
}

extension List {
    @_disfavoredOverload
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init(selection: selection) { ForEach(data, id: id, content: rowContent) }
    }

    @_disfavoredOverload
    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \.id, selection: selection, rowContent: rowContent)
    }

    @_disfavoredOverload
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == OutlineGroup<Data, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    @_disfavoredOverload
    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Data, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, selection: selection, rowContent: rowContent)
    }

    @_disfavoredOverload
    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Content == OutlineGroup<Binding<Data>, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(selection: selection) { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    @_disfavoredOverload
    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Binding<Data>, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, selection: selection, rowContent: rowContent)
    }

    @_disfavoredOverload
    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<RowContent, Data>> {
        self.init(selection: selection) { ForEach(data, id: id, editActions: editActions, content: rowContent) }
    }

    @_disfavoredOverload
    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<RowContent, Data>> {
        self.init(data, id: \.id, editActions: editActions, selection: selection, rowContent: rowContent)
    }

    @_disfavoredOverload
    /// One row for each number of a range that does not change.
    public init<RowContent: View>(
        _ data: Range<Int>, selection: Binding<SelectionValue>,
        @ViewBuilder rowContent: @escaping (Int) -> RowContent
    ) where Content == ForEach<Range<Int>, Int, RowContent> {
        self.init(selection: selection) { ForEach(data, content: rowContent) }
    }
}

extension List where SelectionValue == Never {
    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == ForEach<Data, ID, RowContent> {
        self.init { ForEach(data, id: id, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == ForEach<Data, Data.Element.ID, RowContent> {
        self.init(data, id: \.id, rowContent: rowContent)
    }

    public init<Data: RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Content == OutlineGroup<Data, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    public init<Data: RandomAccessCollection, RowContent: View>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Data.Element) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Data, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, rowContent: rowContent)
    }

    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, children: WritableKeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Content == OutlineGroup<Binding<Data>, ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init { OutlineGroup(data, id: id, children: children, content: rowContent) }
    }

    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, children: WritableKeyPath<Data.Element, Data?>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Content == OutlineGroup<Binding<Data>, Data.Element.ID, RowContent, RowContent, DisclosureGroup<RowContent, OutlineSubgroupChildren>> {
        self.init(data, id: \.id, children: children, rowContent: rowContent)
    }

    public init<Data: MutableCollection & RandomAccessCollection, ID: Hashable, RowContent: View>(
        _ data: Binding<Data>, id: KeyPath<Data.Element, ID>, editActions: EditActions<Data>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, ID>, ID, EditableCollectionContent<RowContent, Data>> {
        self.init { ForEach(data, id: id, editActions: editActions, content: rowContent) }
    }

    public init<Data: MutableCollection & RandomAccessCollection, RowContent: View>(
        _ data: Binding<Data>, editActions: EditActions<Data>,
        @ViewBuilder rowContent: @escaping (Binding<Data.Element>) -> RowContent
    ) where Data.Element: Identifiable, Data.Index: Hashable, Content == ForEach<IndexedIdentifierCollection<Data, Data.Element.ID>, Data.Element.ID, EditableCollectionContent<RowContent, Data>> {
        self.init(data, id: \.id, editActions: editActions, rowContent: rowContent)
    }

    /// One row for each number of a range that does not change.
    public init<RowContent: View>(
        _ data: Range<Int>,
        @ViewBuilder rowContent: @escaping (Int) -> RowContent
    ) where Content == ForEach<Range<Int>, Int, RowContent> {
        self.init { ForEach(data, content: rowContent) }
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
    private var pressed: (tag: AnyHashable, at: Date)?

    /// Whether this click follows another one on the same row soon enough to be the second of the two.
    mutating func isSecondClick(on tag: AnyHashable) -> Bool {
        let now = Date()
        defer { pressed = (tag, now) }
        guard let pressed, pressed.tag == tag, now.timeIntervalSince(pressed.at) < 0.4 else { return false }
        return true
    }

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
        choose(rows[next], in: rows, selection: selection)
        return rows[next]
    }

    /// Chooses only this row.
    mutating func choose(_ tag: AnyHashable, in rows: [AnyHashable], selection: _ListSelection) {
        selection.choose(tag, rows, nil, [])
        anchor = tag
        lead = tag
    }
}

private struct RowSelectionKeys: _RemoveGlobalActorIsolation, ViewModifier {
    let selection: _ListSelection?
    let rows: [AnyHashable]
    @Binding var cursor: RowSelectionCursor
    let scroll: ScrollViewProxy
    /// The text a row is found by when it is typed, by its place in `rows`.
    let title: (Int) -> String?
    let onFocus: (Bool) -> Void
    @State private var focused = false
    @State private var typed = _TypedRows()

    func body(content: Content) -> some View {
        content
            ._focusable(selection != nil && !rows.isEmpty) {
                focused = $0
                onFocus($0)
            }
            .onKeyPress(keys: [.upArrow, .downArrow]) { press in
                guard focused, let selection, press.modifiers.isEmpty,
                      let tag = cursor.move(press.key == .downArrow ? 1 : -1, in: rows, selection: selection)
                else { return .ignored }
                scroll.scrollTo(tag)
                return .handled
            }
            .onKeyPress(characters: .alphanumerics.union(.punctuationCharacters).union(.symbols).union(.init(charactersIn: " "))) { press in
                guard focused, let selection, press.modifiers.subtracting([.shift, .capsLock]).isEmpty,
                      let index = typed.find(press.characters, from: rows.firstIndex(where: selection.isSelected),
                                             count: rows.count, title: title)
                else { return .ignored }
                cursor.choose(rows[index], in: rows, selection: selection)
                scroll.scrollTo(rows[index])
                return .handled
            }
    }
}

nonisolated extension View {
    func _rowSelectionKeys(_ selection: _ListSelection?, rows: [AnyHashable],
                           cursor: Binding<RowSelectionCursor>, scroll: ScrollViewProxy,
                           title: @escaping (Int) -> String?,
                           onFocus: @escaping (Bool) -> Void = { _ in }) -> some View {
        modifier(RowSelectionKeys(selection: selection, rows: rows, cursor: cursor, scroll: scroll, title: title,
                                  onFocus: onFocus))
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
    var outline: ListRowOutline?
    /// Whether the row is a link.
    var isLink = false
    /// Whether a modifier of its view lets it be dragged.
    var isDraggable = false
    /// How many sections begin before it, besides one that begins the list.
    var sectionsBefore = 0
    /// Its place among the rows that are marked every other one. The odd ones are.
    var position = 0
}

/// Where the rows of a list end.
struct _ListRowsEnd: Equatable {
    var height = 0.0
    var position = 0
}

private final class ListMoveGroup {
    let token: Int
    let indices: [AnyHashable: Int]
    let perform: ((IndexSet, Int) -> Void)?
    let delete: ((IndexSet) -> Void)?
    let insert: (types: [String], perform: (Int, _DragPayload) -> Bool)?

    init?(token: Int, sources: [ListRowSource], of collection: any _ListForEach) {
        let edits = collection.listEdits
        guard edits.move != nil || edits.delete != nil || edits.insert != nil else { return nil }
        self.token = token
        indices = Dictionary(sources.enumerated().map { ($0.element.key, $0.offset) }, uniquingKeysWith: { first, _ in first })
        perform = edits.move
        delete = edits.delete
        insert = edits.insert
    }
}

private struct ListRowMove {
    let group: ListMoveGroup
    let source: AnyHashable

    /// Which rows of its collection are dragged to change their order, or `nil` when it is something to insert.
    private func moved(_ payload: _DragPayload, in list: UUID) -> IndexSet? {
        guard group.perform != nil else { return nil }
        let sources = payload.items.compactMap { item -> Int? in
            guard let drag = item as? ListDrag, drag.list == list, drag.group == group.token else { return nil }
            return group.indices[drag.source]
        }
        return sources.isEmpty ? nil : IndexSet(sources)
    }

    /// Whether something can be done with `payload` beside this row of `list`.
    func takes(_ payload: _DragPayload, in list: UUID) -> Bool {
        moved(payload, in: list) != nil || group.insert != nil && !payload.items.allSatisfy { $0 is ListDrag }
    }

    /// Takes what is dropped before or after the row, and returns whether it did.
    func take(_ payload: _DragPayload, at edge: Edge, in list: UUID) -> Bool {
        guard let row = group.indices[source] else { return false }
        let offset = row + (edge == .bottom ? 1 : 0)
        guard let sources = moved(payload, in: list) else { return group.insert?.perform(offset, payload) ?? false }
        // Right after a row that moves alone, or between those that move, is where they begin.
        let run = sources.rangeView.first { $0.contains(offset - 1) && ($0.contains(offset) || $0.count == 1) }
        group.perform?(sources, run?.lowerBound ?? offset)
        return true
    }
}

private struct ListRowSource {
    let key: AnyHashable
    let tag: AnyHashable?
    let makeView: () -> any View
}

private typealias ListEdits = (move: ((IndexSet, Int) -> Void)?, delete: ((IndexSet) -> Void)?,
                               insert: (types: [String], perform: (Int, _DragPayload) -> Bool)?)

private protocol _ListForEach {
    var listRowSources: [ListRowSource]? { get }
    var rowType: Any.Type { get }
    var listEdits: ListEdits { get }
}

extension ForEach: _ListForEach where Content: View {
    fileprivate var rowType: Any.Type { Content.self }
    fileprivate var listEdits: ListEdits { (_moveRows, _deleteRows, _insertRows) }

    fileprivate var listRowSources: [ListRowSource]? {
        // Containers can expand to more than one row per element. Use the usual flattening path for them.
        guard !(Content.self is any _SectionView.Type), !(Content.self is any _ViewSequence.Type),
              !(Content.self is any _OptionalListRow.Type), (Content.self as? any _ListGroupHolder.Type)?._holdsGroup != true else { return nil }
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

private protocol _ListOutline { var listNodes: [_OutlineNode] { get } }
extension OutlineGroup: _ListOutline { fileprivate var listNodes: [_OutlineNode] { nodes } }

/// A group that opens under its label. In a list, its label and what it holds are rows of a tree.
protocol _ListDisclosure: _ListGroupHolder {
    var _listParts: (isExpanded: Binding<Bool>?, label: Any, content: Any) { get }
}

extension _ListDisclosure {
    static var _holdsGroup: Bool { true }
    var _modifiedGroup: (any View)? { nil }
}

/// A group that opens, or one with modifiers.
protocol _ListGroupHolder {
    static var _holdsGroup: Bool { get }
    /// What is modified, when it is a group.
    var _modifiedGroup: (any View)? { get }
}

extension ModifiedContent: _ListGroupHolder where Content: View {
    static var _holdsGroup: Bool { (Content.self as? any _ListGroupHolder.Type)?._holdsGroup ?? false }
    var _modifiedGroup: (any View)? { Self._holdsGroup ? content : nil }
}

/// Where a row is in a tree, and whether what is inside it shows; `nil` when it holds nothing.
private struct ListRowOutline {
    let id: AnyHashable
    let level: Int
    let isOpen: Bool?
    /// Who says whether it is open, when it is not the list.
    var isExpanded: Binding<Bool>?
}

private protocol _OptionalListRow {}
extension Optional: _OptionalListRow {}

private protocol _SectionView {
    var _expansion: Binding<Bool>? { get }
    var _parts: (header: Any, content: Any, footer: Any) { get }
}

extension Section: _SectionView {
    fileprivate var _expansion: Binding<Bool>? { isExpanded }
    fileprivate var _parts: (header: Any, content: Any, footer: Any) { (header, content, footer) }
}

/// The header of a section that opens and closes.
private struct _CollapsibleHeader: _RemoveGlobalActorIsolation, View {
    let header: AnyView
    let isExpanded: Binding<Bool>

    var body: some View {
        HStack(spacing: 4) {
            header
            Spacer(minLength: 0)
            Image(systemName: isExpanded.wrappedValue ? "chevron.down" : "chevron.right")
                .font(.system(size: 9, weight: .bold))
        }
        .contentShape(Rectangle())
        ._onPress { isExpanded.wrappedValue.toggle() }
        ._accessibilityToggle(.disclosure, isOn: isExpanded.wrappedValue)
    }
}

/// Headers and footers are indexed along with rows. A data row keeps its factory until the viewport needs it.
/// `opensGroups` is whether the groups that open are rows of a tree, and not views with a style of their own.
private func listRows(of content: Any, expanded: Set<AnyHashable>, opensGroups: Bool, hasFooters: Bool)
    -> (rows: [ListRow], usesRowStyling: Bool, hasLinks: Bool, nextPosition: Int) {
    var rows: [ListRow] = []
    var seen: [ListRow.ID: Int] = [:]
    var usesRowStyling = false
    var hasLinks = false
    var group = 0
    var level = 0
    var isTree = false
    var sectionsBefore = 0
    var beginsWithSection = false

    /// The group that a modifier is on, whose rows all get the modifier.
    func modifiedGroup(in modified: Any) -> (any View)? {
        opensGroups ? (modified as? any _ListGroupHolder)?._modifiedGroup : nil
    }

    func add(_ makeView: @escaping () -> any View, tag: AnyHashable?, as kind: ListRow.Kind, move: ListRowMove? = nil,
             outline: ListRowOutline? = nil, type: Any.Type? = nil, isDraggable: Bool = false) {
        let isLink = kind == .row && type.map(isRowLink) ?? false
        if isLink { hasLinks = true }
        // A link that shows a view has no value to tell its row by.
        let tag = tag ?? (isLink ? AnyHashable("link \(rows.count)") : nil)
        let key = ListRow.ID(kind: kind, tag: tag, occurrence: 0)
        let occurrence = seen[key, default: 0]
        seen[key] = occurrence + 1
        let place = level > 0 && kind == .row ? ListRowOutline(id: AnyHashable(rows.count), level: level, isOpen: nil) : nil
        rows.append(ListRow(id: ListRow.ID(kind: kind, tag: tag, occurrence: occurrence), makeView: makeView, move: move,
                            outline: outline ?? place, isLink: isLink,
                            isDraggable: isDraggable, sectionsBefore: sectionsBefore))
        sectionsBefore = 0
    }

    /// `path` tells apart the views of the app that are opened, and `modify` puts on each row the modifiers written
    /// around a view that gives several.
    func visit(_ value: Any, inheritedTag: AnyHashable? = nil, kind: ListRow.Kind = .row, path: [AnyHashable] = [],
               modify: (() -> (any View) -> any View)? = nil) {
        func made(_ view: @escaping () -> any View) -> () -> any View {
            guard let modify = modify?() else { return view }
            return { modify(view()) }
        }
        if let collection = value as? any _ListForEach, kind == .row, let sources = collection.listRowSources {
            let moveGroup = ListMoveGroup(token: group, sources: sources, of: collection)
            group += 1
            // The modifiers written around the collection are on every row.
            let isDraggable = modify == nil ? rowDragParts(of: collection.rowType) > 0
                : sources.first.map { rowDragParts(of: type(of: made($0.makeView)())) > 0 } ?? false
            for source in sources {
                let move = moveGroup.map { ListRowMove(group: $0, source: source.key) }
                add(made(source.makeView), tag: source.tag ?? inheritedTag, as: kind, move: move, type: collection.rowType, isDraggable: isDraggable)
            }
        } else if let tree = value as? any _ListOutline, kind == .row {
            usesRowStyling = true
            isTree = true
            func list(_ nodes: [_OutlineNode], level: Int) {
                for node in nodes {
                    let isOpen = expanded.contains(node.id)
                    add(made(node.view), tag: listTag(of: node.view()) ?? node.id, as: .row,
                        outline: ListRowOutline(id: node.id, level: level, isOpen: node.children == nil ? nil : isOpen),
                        isDraggable: rowDragParts(of: type(of: node.view())) > 0)
                    if isOpen, let children = node.children { list(children(), level: level + 1) }
                }
            }
            list(tree.listNodes, level: level)
        } else if opensGroups, kind == .row, let disclosure = value as? any _ListDisclosure {
            usesRowStyling = true
            isTree = true
            let parts = disclosure._listParts
            let id = AnyHashable(path + ["group"])
            let isOpen = parts.isExpanded?.wrappedValue ?? expanded.contains(id)
            let label = parts.label as? any View ?? EmptyView()
            add(made { label }, tag: (value as? any View).flatMap { listTag(of: $0) } ?? listTag(of: label) ?? inheritedTag, as: kind,
                outline: ListRowOutline(id: id, level: level, isOpen: isOpen, isExpanded: parts.isExpanded),
                isDraggable: rowDragParts(of: type(of: label)) > 0)
            guard isOpen else { return }
            level += 1
            visit(parts.content, path: path + ["group"], modify: modify)
            level -= 1
        } else if let sequence = value as? any _ViewSequence {
            for (index, element) in sequence._sequence().enumerated() {
                visit(element.view, inheritedTag: element.id ?? inheritedTag, kind: kind,
                      path: path + [element.id ?? AnyHashable(index)], modify: modify)
            }
        } else if let section = value as? any _SectionView, kind == .row {
            usesRowStyling = true
            if rows.isEmpty && !beginsWithSection { beginsWithSection = true } else { sectionsBefore += 1 }
            let parts = section._parts
            if let isExpanded = section._expansion, let header = parts.header as? any View {
                add({ _CollapsibleHeader(header: AnyView(header), isExpanded: isExpanded) }, tag: nil, as: .header)
                guard isExpanded.wrappedValue else { return }
            } else {
                visit(parts.header, kind: .header, path: path + ["header"], modify: modify)
            }
            visit(parts.content, path: path + ["content"], modify: modify)
            if hasFooters { visit(parts.footer, kind: .footer, path: path + ["footer"], modify: modify) }
        } else if value is any _OptionalListRow {
            if let wrapped = Mirror(reflecting: value).children.first?.value {
                visit(wrapped, inheritedTag: inheritedTag, kind: kind, path: path, modify: modify)
            }
        } else if let modified = value as? any _ModifiedSplit, let content = modified._splitContent ?? modifiedGroup(in: value) {
            // What is written around several rows goes on each of them, or on the first if it is to happen once.
            var isApplied = false
            visit(content, inheritedTag: (value as? any View).flatMap { listTag(of: $0) } ?? inheritedTag, kind: kind, path: path) {
                let outer = modify?()
                let isOwn = !(modified._appliesOnce && isApplied)
                isApplied = true
                return { view in
                    let own = isOwn ? modified._modify(view) : view
                    return outer?(own) ?? own
                }
            }
        } else if let view = value as? any View, !(value is EmptyView) {
            if let body = _openedBody(of: view, at: path) {
                visit(body, inheritedTag: inheritedTag, kind: kind, path: path + ["body"], modify: modify)
                return
            }
            let row = made { view }
            let shown = modify == nil ? view : row()
            if !_ListRowDecoration(of: shown).isEmpty { usesRowStyling = true }
            add(row, tag: kind == .row ? listTag(of: view) ?? inheritedTag : nil, as: kind, type: type(of: view),
                isDraggable: rowDragParts(of: type(of: shown)) > 0)
        }
    }

    visit(content)
    if isTree {
        // The rows without anything to open line up with the others.
        for index in rows.indices where rows[index].id.kind == .row && rows[index].outline == nil {
            rows[index].outline = ListRowOutline(id: AnyHashable(index), level: 0, isOpen: nil)
        }
    }
    // The first row of a section is marked, unless it begins the list. A header has no place of its own.
    var position = 0
    for index in rows.indices {
        if rows[index].sectionsBefore > 0 { position = 1 }
        rows[index].position = position
        if rows[index].id.kind != .header { position += 1 }
    }
    return (rows, usesRowStyling, hasLinks, position)
}

/// The rows of a list, which take its whole width.
public struct _ListRows<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var scheme
    @Environment(\.listStyle) private var style
    @Environment(\._listSettings) private var settings
    @Environment(\._isInSidebar) private var isInSidebar
    @Environment(\._tint) private var tint
    @Environment(\.sidebarRowSize) private var sidebarRows
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.navigator) private var navigator
    @Environment(\.disclosureGroupStyle) private var groupStyle
    @Environment(\.defaultMinListRowHeight) private var minHeight
    @Environment(\.defaultMinListHeaderHeight) private var minHeaderHeight
    let scroll: ScrollViewProxy
    let viewport: ScrollGeometry
    /// Told which rows are the first and the last.
    let ends: ListEnds
    /// Told where the rows end, when the list goes on marking every other one below them.
    var onEnd: (_ListRowsEnd) -> Void = { _ in }
    @State private var cursor = RowSelectionCursor()
    @State private var isFocused = false
    @State private var listIdentity = UUID()
    /// The elements of a tree whose contents show.
    @State private var expanded: Set<AnyHashable> = []
    @State private var links = _RowLinks()
    /// The row whose link the next column of a split view shows, when nothing of the app is selected by the list.
    @State private var followed: AnyHashable?

    public var body: some View {
        let metrics = metrics
        // The list at the side of a window has no footers.
        let listed = listRows(of: content, expanded: expanded, opensGroups: groupStyle is AutomaticDisclosureGroupStyle,
                              hasFooters: !metrics.isSidebar)
        let rows = listed.rows
        // The links at the side of a split view are chosen, by clicks or by the keyboard, to see where they lead.
        let followsLinks = selection == nil && listed.hasLinks && navigator?.isColumn == true
        let selection = selection ?? (followsLinks ? _ListSelection(one: Binding<AnyHashable?>(
            get: { followed }, set: { tag in
                followed = tag
                if let tag { follow(tag) }
            })) : nil)
        let selectable = selection == nil || settings.isSelectionDisabled ? []
            : listed.rows.filter { $0.id.kind == .row && $0.id.tag != nil && (!followsLinks || $0.isLink) }
        let all = selectable.compactMap(\.id.tag)
        ends.list = listIdentity
        ends.first = rows.first { $0.id.kind == .row }?.move
        ends.last = rows.last { $0.id.kind == .row }?.move
        // Any of the selected rows takes the others with it.
        let canDrag = rows.contains { $0.isDraggable || $0.move?.group.perform != nil }
        let isLight = !canDrag && selection == nil && !listed.hasLinks && !listed.usesRowStyling && !alternates && settings.menu == nil
            && settings.primaryAction == nil
        return VirtualRows(rows: rows, viewport: viewport, topInset: metrics.top,
                           id: { $0.id }, scrollID: { $0.id.tag }) { row, index in
            let value = row.makeView()
            let decoration = _ListRowDecoration(of: value)
            if isLight, decoration.isEmpty, row.move == nil, row.outline == nil {
                AnyView(value)
                    .padding(.vertical, 4)
                    ._rowHeight(minimum: minRowHeight)
                    .padding(.leading, metrics.leading)
                    .padding(.trailing, metrics.trailing)
                    ._rowLine(leading: metrics.leading, trailing: metrics.separatorTrailing) {
                        if metrics.hasSeparators && index + 1 < rows.count { Divider() }
                    }
                    ._accessibilityRow()
            } else {
                styledRow(row, view: AnyView(value), parts: rowDragParts(of: type(of: value)), decoration: decoration, selection: selection,
                          all: all, index: index, rows: rows, canDrag: canDrag)
                    .padding(.top, Double(row.sectionsBefore) * metrics.sectionGap)
            }
        }
        .transformEnvironment(\.self) { environment in
            environment._formLayout = .listRow
            environment._listLabel = _ListLabelLook(column: metrics.iconColumn, gap: metrics.iconGap, takesTint: metrics.isSidebar)
            guard let font = metrics.font else { return }
            // The rows of a sidebar have the size chosen for them and a line, unless they say otherwise.
            environment.font = font
            environment.lineLimit = 1
            guard isFaint else { return }
            let isDark = environment.colorScheme == .dark
            environment._dimForeground(to: _ListMetrics.faintInk(isDark: isDark))
            environment._listLabel?.opacity = isDark ? 0.4 : 0.33
        }
        .padding(.top, metrics.top)
        .padding(.bottom, metrics.bottom)
        .onGeometryChange(for: _ListRowsEnd.self) { [bottom = metrics.bottom, position = listed.nextPosition] in
            _ListRowsEnd(height: Double($0.size.height) - bottom, position: position)
        } action: { if alternates { onEnd($0) } }
        ._rowSelectionKeys(selection, rows: all, cursor: $cursor, scroll: scroll,
                           title: { typeSelectText(of: selectable[$0].makeView()) }) { isFocused = $0 }
        .frame(maxWidth: .infinity, alignment: .leading)
        ._accessibility(.list, label: metrics.isSidebar ? "Sidebar" : nil, children: .contained)
    }

    private var metrics: _ListMetrics { _ListMetrics(style, isInSidebar: isInSidebar, sidebarRows: sidebarRows) }

    private var minRowHeight: Double { max(minHeight, metrics.rowHeight) }

    /// Whether the list is at the side of a window that is not in use, where what has no color of its own is fainter.
    private var isFaint: Bool { metrics.isSidebar && activeState == .inactive }

    /// Goes where the link that is a row leads.
    private func follow(_ tag: AnyHashable) {
        links.found[tag]?._follow(navigator)
    }

    /// Whether a row is among the chosen ones.
    private func isChosen(_ row: ListRow, _ selection: _ListSelection?) -> Bool {
        row.id.tag.map { selection?.isSelected($0) ?? false } == true
    }

    private var alternates: Bool {
        settings.alternatesBackgrounds ?? (style as? any _AlternatingListStyle)?.alternatesRowBackgrounds ?? false
    }

    /// What deletes a row by swiping it, when its collection lets it.
    private func deletion(of row: ListRow, _ decoration: _ListRowDecoration) -> (() -> Void)? {
        guard let move = row.move, let delete = move.group.delete, !decoration.isDeleteDisabled,
              let index = move.group.indices[move.source] else { return nil }
        return { delete(IndexSet(integer: index)) }
    }

    /// The room before a row of a tree, with the arrow that shows or hides what it holds.
    private func disclosure(_ outline: ListRowOutline) -> some View {
        ZStack {
            if let isOpen = outline.isOpen {
                Image(systemName: isOpen ? "chevron.down" : "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(HierarchicalShapeStyle.secondary)
                    .frame(width: 13, height: 16)
                    .contentShape(Rectangle())
                    ._onPress {
                        if let isExpanded = outline.isExpanded {
                            isExpanded.wrappedValue = !isOpen
                        } else if isOpen {
                            expanded.remove(outline.id)
                        } else {
                            expanded.insert(outline.id)
                        }
                    }
                    ._accessibilityToggle(.disclosure, isOn: isOpen)
            }
        }
        .frame(width: 13)
        // The arrow is before the margin of the rows and what is inside goes a step further each level.
        .padding(.leading, 2 + Double(outline.level) * 13)
        .padding(.trailing, -6)
    }

    /// The rows an action on `tag` is about: all the selected ones when it is one of them.
    private func targets(of tag: AnyHashable, in all: [AnyHashable], _ selection: _ListSelection?) -> Set<AnyHashable> {
        guard let selection, selection.isSelected(tag) else { return [tag] }
        return Set(all.filter(selection.isSelected))
    }

    /// The line at an edge of a row: the one the list draws unless the row hides it, or the one it asks for.
    @ViewBuilder private func separator(_ visibility: Visibility, _ tint: Color?, isDefault: Bool = false) -> some View {
        if visibility == .visible || (visibility == .automatic && (tint != nil || isDefault)) {
            if let tint { Rectangle().fill(tint).frame(height: 1) } else { Divider() }
        }
    }

    /// The header or the footer of a section, with the room the sections leave between them.
    private func heading(_ row: ListRow, _ view: AnyView, index: Int, rows: [ListRow]) -> some View {
        let isSidebar = metrics.isSidebar
        let isFirst = index == 0 && row.id.kind == .header && row.sectionsBefore == 0
        return view
            .font(.system(size: 11, weight: .semibold))
            .transformEnvironment(\.self) { environment in
                let isDark = environment.colorScheme == .dark
                if !isSidebar { environment._listLabel = nil }
                // The icons of a sidebar keep their color.
                environment._dimForeground(to: isSidebar ? _ListMetrics.faintInk(isDark: isDark) : isDark ? 0.55 : 0.5)
            }
            .frame(maxWidth: .infinity, minHeight: isSidebar ? 19 : max(28, minHeaderHeight ?? 0), alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, metrics.leading - (isSidebar ? 2 : 0))
            .padding(.trailing, metrics.trailing)
            .overlay(alignment: .bottom) {
                if metrics.hasSeparators && index + 1 < rows.count && (isFirst || !alternates) {
                    Divider().padding(.leading, isFirst ? 0 : metrics.leading)
                        .padding(.trailing, isFirst ? 0 : metrics.separatorTrailing)
                }
            }
            // The first header is at the very top, with the room of the rows after it.
            .padding(.top, !isFirst ? 0 : isSidebar ? metrics.sectionGap - metrics.top : -metrics.top)
            .padding(.bottom, isFirst && !isSidebar ? metrics.top : 0)
    }

    /// The rows that are dragged from `row`: all the selected ones when it is one of them. Those that carry nothing stay.
    private func companions(of row: ListRow, isChosen: Bool, in rows: [ListRow], _ selection: _ListSelection?) -> [_DragRow.Companion] {
        (isChosen ? rows.filter { $0.id.kind == .row && self.isChosen($0, selection) } : [row]).map { row in
            var items: [Any] = []
            if let move = row.move, move.group.perform != nil, !_ListRowDecoration(of: row.makeView()).isMoveDisabled {
                items = [ListDrag(list: listIdentity, group: move.group.token, source: move.source)]
            }
            return .init(id: ListRowPlace(list: listIdentity, row: row.id), items: items) { dragged(with: row.makeView()) }
        }
    }

    @ViewBuilder private func styledRow(_ row: ListRow, view: AnyView, parts: Int, decoration: _ListRowDecoration,
                                        selection: _ListSelection?, all: [AnyHashable], index: Int, rows: [ListRow],
                                        canDrag: Bool) -> some View {
        if row.id.kind != .row {
            // Nothing written on them drags them.
            heading(row, AnyView(view.environment(\._rowDragParts, parts)), index: index, rows: rows)
                ._accessibilityRow()
        } else {
            let metrics = metrics
            let insets = decoration.insets ?? EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)
            let chosen = isChosen(row, selection)
            let previous = index > 0 && isChosen(rows[index - 1], selection)
            let next = index + 1 < rows.count && isChosen(rows[index + 1], selection)
            let link = row.isLink ? row.id.tag.map { _RowLinkPlace(links: links, tag: $0, isSelectable: selection != nil) } : nil
            let followsOnChoice = self.selection == nil && navigator?.isColumn == true
            let fill = metrics.selectionInset
            let drag = canDrag ? _DragRow(id: ListRowPlace(list: listIdentity, row: row.id)) {
                companions(of: row, isChosen: chosen, in: rows, selection)
            } : nil
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    if let outline = row.outline { disclosure(outline) }
                    HStack(spacing: 6) {
                        view.transformEnvironment(\.self) {
                            $0._rowLinks = link
                            $0._rowDragParts = parts
                            if let tint = decoration.tint { $0._listLabel?.tint = tint }
                        }
                        if let badge = decoration.badge {
                            Spacer(minLength: 0)
                            // It is the value of the text it goes with.
                            _RowBadge(badge: badge).accessibilityHidden(true)
                        }
                    }
                    .padding(insets)
                    .modifier(_RowPicture(row: drag, height: minRowHeight))
                    .padding(.leading, metrics.leading - fill)
                }
                ._rowHeight(minimum: minRowHeight)
                .contentShape(Rectangle())
                ._onPress(isButton: false) {
                    if let selection, let tag = row.id.tag, !decoration.isSelectionDisabled, !settings.isSelectionDisabled { cursor.click(tag, in: all, selection: selection) }
                    if let link, !followsOnChoice { follow(link.tag) }
                    if let action = settings.primaryAction, let tag = row.id.tag, cursor.isSecondClick(on: tag) {
                        action(targets(of: tag, in: all, selection))
                    }
                }
                .modifier(_RowMenu(menu: settings.menu, items: { row.id.tag.map { targets(of: $0, in: all, selection) } ?? [] }))
            }
            .padding(.trailing, metrics.trailing - fill)
            .modifier(_SelectedRow(isSelected: chosen, isFocused: isFocused))
            // Selected rows one after another make a single shape.
            .background {
                _RowShape(radius: metrics.radius, top: !(chosen && previous), bottom: !(chosen && next))
                    .fill(chosen ? _RowSelection.fill(isFocused: isFocused, scheme, tint: tint)
                          : alternates && !row.position.isMultiple(of: 2) ? _RowSelection.stripe(scheme) : Color.clear)
            }
            ._rowLine(isTop: true, leading: metrics.leading - fill, trailing: metrics.leading - fill) {
                separator(decoration.separator.top, decoration.separatorTint.top)
            }
            ._rowLine(leading: metrics.leading - fill, trailing: metrics.separatorTrailing - fill) {
                separator(decoration.separator.bottom, decoration.separatorTint.bottom,
                          isDefault: metrics.hasSeparators && !alternates && index + 1 < rows.count && !chosen && !next)
            }
            .padding(.horizontal, fill)
            .modifier(_DraggedRow(row: drag))
            .background(decoration.background ?? AnyView(EmptyView()))
            .swipeable(decoration, delete: deletion(of: row, decoration))
            .overlay {
                if let move = row.move { ListDropZones(list: listIdentity, move: move) }
            }
            ._accessibilityRow(isSelected: chosen, level: row.outline?.level, select: selection.flatMap { selection in
                decoration.isSelectionDisabled || settings.isSelectionDisabled ? nil
                    : row.id.tag.map { tag in { cursor.click(tag, in: all, selection: selection) } }
            })
        }
    }
}

/// The measures of the rows of a list on the Mac.
struct _ListMetrics {
    /// Whether the list looks like the one at the side of a window.
    let isSidebar: Bool
    /// The room before and after the content of a row.
    var leading = 16.0, trailing = 16.0
    /// Where the line between two rows ends.
    var separatorTrailing = 16.0
    /// The room around all the rows.
    var top = 10.0, bottom = 10.0
    /// How far from the edges a selected row is marked, and the radius of its corners.
    var selectionInset = 10.0, radius = 5.0
    var rowHeight = 24.0
    var hasSeparators = true
    var sectionGap = 20.0

    /// The font of the rows, when the list has one of its own.
    var font: Font?
    /// The room for the icons of the labels, and between them and the titles.
    var iconColumn = 16.0, iconGap = 6.0

    /// The text of the headers of a sidebar, and all of it in a window that is not in use.
    static func faintInk(isDark: Bool) -> Double { isDark ? 0.3 : 0.267 }

    static func sidebarSurface(isDark: Bool) -> Color { Color(white: (isDark ? 40 : 240) / 255.0) }

    init(_ style: any ListStyle, isInSidebar: Bool, sidebarRows: SidebarRowSize = .medium) {
        isSidebar = style is SidebarListStyle || (isInSidebar && style is DefaultListStyle)
        if isSidebar {
            iconGap = 4
            switch sidebarRows {
            case .small: (rowHeight, font, iconColumn) = (24, .subheadline, 16)
            case .large: (rowHeight, font, iconColumn) = (32, .title3, 24)
            default: (rowHeight, font, iconColumn) = (28, .body, 20)
            }
            hasSeparators = false
            sectionGap = 13
        } else if style is PlainListStyle || style is BorderedListStyle {
            leading = style is BorderedListStyle ? 6 : 8
            trailing = 8
            separatorTrailing = style is PlainListStyle ? 0 : 8
            top = 0
            bottom = 0
            selectionInset = 0
            radius = 0
            if style is PlainListStyle { sectionGap = 0 }
        }
    }
}

/// The colors of the rows of a list or a table.
enum _RowSelection {
    /// Behind a selected row: the accent while the keyboard is on the list, and gray otherwise.
    static func fill(isFocused: Bool, _ scheme: ColorScheme, tint: Color?) -> Color {
        isFocused ? _ControlPalette(scheme, tint: tint).accent
            : scheme == .dark ? Color(white: 70 / 255.0) : Color(white: 220 / 255.0)
    }

    /// Behind every other row.
    static func stripe(_ scheme: ColorScheme) -> Color {
        scheme == .dark ? Color(white: 1, opacity: 0.05)
            : Color(red: 243 / 255.0, green: 245 / 255.0, blue: 244 / 255.0)
    }
}

/// Draws what is on the accent of a selected row in white, as the Mac does while the keyboard is on the list.
struct _SelectedRow: _RemoveGlobalActorIsolation, ViewModifier {
    let isSelected: Bool
    let isFocused: Bool

    func body(content: Content) -> some View {
        let isMarked = isSelected && isFocused
        content.transformEnvironment(\.self) {
            $0.backgroundProminence = isMarked ? .increased : .standard
            if isMarked { $0.foregroundStyle = AnyShapeStyle(Color.white) }
        }
    }
}

/// A row with round corners at the ends where no other one follows it.
struct _RowShape: Shape {
    var radius: Double
    var top = true
    var bottom = true

    func path(in rect: CGRect) -> Path {
        let above = top ? radius : 0, below = bottom ? radius : 0
        return UnevenRoundedRectangle(topLeadingRadius: above, bottomLeadingRadius: below,
                                      bottomTrailingRadius: below, topTrailingRadius: above).path(in: rect)
    }
}

/// The rows that a list or a table with every other row marked goes on drawing below the last one.
struct _EmptyStripes: Shape {
    let firstIndex: Int
    let height: Double
    let inset: Double
    let radius: Double

    func path(in rect: CGRect) -> Path {
        var path = Path()
        var index = firstIndex
        var y = Double(rect.minY)
        while y < Double(rect.maxY) {
            if !index.isMultiple(of: 2) {
                path.addRoundedRect(in: CGRect(x: Double(rect.minX) + inset, y: y, width: max(0, Double(rect.width) - 2 * inset),
                                               height: min(height, Double(rect.maxY) - y)),
                                    cornerSize: CGSize(width: radius, height: radius))
            }
            index += 1
            y += height
        }
        return path
    }
}

/// Opens the menu a list was given for its rows.
private struct _RowMenu: _RemoveGlobalActorIsolation, ViewModifier {
    let menu: ((Set<AnyHashable>) -> AnyView)?
    let items: () -> Set<AnyHashable>

    func body(content: Content) -> some View {
        if let menu { content.contextMenu { menu(items()) } } else { content }
    }
}

/// Tells a row apart from those of other lists.
private struct ListRowPlace: Hashable {
    let list: UUID
    let row: ListRow.ID
}

/// What is seen of a row that is dragged: its content, from margin to margin, without what marks it.
struct _RowPicture: _RemoveGlobalActorIsolation, ViewModifier {
    let row: _DragRow?
    let height: Double

    func body(content: Content) -> some View {
        if let row { content._rowHeight(minimum: height)._dragRow(row, isPicture: true) } else { content }
    }
}

/// A row that can be dragged by any place of it.
struct _DraggedRow: _RemoveGlobalActorIsolation, ViewModifier {
    let row: _DragRow?

    func body(content: Content) -> some View {
        if let row { content.contentShape(Rectangle())._dragRow(row) } else { content }
    }
}

private struct ListDrag {
    let list: UUID
    let group: Int
    let source: AnyHashable
}

/// The first and the last rows of a list, for what is dropped where there are none.
final class ListEnds: @unchecked Sendable {
    fileprivate var list = UUID()
    fileprivate var first: ListRowMove?
    fileprivate var last: ListRowMove?
}

/// The room of a list before and after its rows, where what is dropped goes to its start or to its end.
private struct ListDropRoom: _RemoveGlobalActorIsolation, View {
    let ends: ListEnds
    let top: Double

    var body: some View {
        let ends = ends, top = top
        Color.clear._onDropTarget(_DropTarget(
            types: [],
            accepts: { payload in [ends.first, ends.last].contains { $0?.takes(payload, in: ends.list) == true } },
            targeted: { _ in }, moved: { _ in },
            perform: { payload, point in
                (point.y < top ? ends.first : ends.last)?.take(payload, at: point.y < top ? .top : .bottom, in: ends.list) ?? false
            }))
    }
}

private struct ListDropZones: _RemoveGlobalActorIsolation, View {
    let list: UUID
    let move: ListRowMove
    @State private var marker: Edge?

    var body: some View {
        VStack(spacing: 0) {
            zone(.top)
            zone(.bottom)
        }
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
                types: move.group.insert?.types ?? [],
                accepts: { move.takes($0, in: list) },
                targeted: { active in
                    if active { marker = edge }
                    else if marker == edge { marker = nil }
                },
                moved: { _ in },
                perform: { payload, _ in move.take(payload, at: edge, in: list) }))
    }
}

nonisolated private extension View {
    /// The row inside a `_SwipeRow` when its modifiers gave it swipe actions.
    @ViewBuilder func swipeable(_ decoration: _ListRowDecoration, delete: (() -> Void)?) -> some View {
        if decoration.hasSwipeActions || delete != nil {
            _SwipeRow(content: self, leading: decoration.leadingActions ?? [],
                      trailing: decoration.trailingActions ?? delete.map {
                          [AnyView(Button("Delete", role: .destructive, action: $0).tint(.red))]
                      } ?? [])
        } else {
            self
        }
    }
}
