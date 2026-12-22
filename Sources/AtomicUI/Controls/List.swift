import Foundation
@_spi(Host) import AtomicCore

/// A container that presents rows of data arranged in a single column (`SwiftUI.List`).
///
/// With a selection, the rows are the views written in its content, one by one, with `ForEach` or in a `Section`; a
/// row is chosen by the value of its `tag`, or else by the identifier its `ForEach` gave it.
public struct List<SelectionValue: Hashable, Content: View>: View {
    public let content: Content
    let selection: _ListSelection?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._scrollContentBackground) private var backgroundVisibility
    @Environment(\.listStyle) private var style
    @Environment(\._listSettings) private var settings
    @Environment(\._isInSidebar) private var isInSidebar
    @State private var viewport = ScrollGeometry()
    @State private var rowsHeight = 0.0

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

    /// A scrolling column of rows from the top, aligned to the leading edge, on the macOS control background.
    public var body: some View {
        let metrics = _ListMetrics(style, isInSidebar: isInSidebar)
        let dark = colorScheme == .dark
        // The side of a window draws its own background.
        let background = metrics.isSidebar ? (isInSidebar ? .clear : Color(white: dark ? 0.14 : 0.94))
            : dark ? Color(white: 30.0 / 255.0) : Color.white
        let alternates = settings.alternatesBackgrounds ?? (style as? any _AlternatingListStyle)?.alternatesRowBackgrounds ?? false
        let isBordered = style is BorderedListStyle
        ScrollViewReader { proxy in
            ScrollView(.vertical) {
                _ListRows(content: content, selection: selection, scroll: proxy, viewport: viewport) { rowsHeight = $0 }
            }
            .background(alignment: .top) {
                if alternates, rowsHeight > 0 {
                    _EmptyStripes(firstIndex: Int(((rowsHeight - metrics.top) / metrics.rowHeight).rounded()),
                                  height: metrics.rowHeight, inset: metrics.selectionInset, radius: metrics.radius)
                        .fill(_RowSelection.stripe(colorScheme))
                        .padding(.top, rowsHeight)
                }
            }
            ._observeScrollViewport { next in
                if shouldUpdateVirtualViewport(from: viewport, to: next) {
                    viewport = next
                }
            }
        }
        .padding(isBordered ? 1 : 0)
        .background(backgroundVisibility == .hidden ? .clear : background)
        .overlay {
            if isBordered { Rectangle().stroke(dark ? Color(white: 0.36) : Color(white: 0.75), lineWidth: 1).padding(0.5) }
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
    let onFocus: (Bool) -> Void
    @State private var focused = false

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
    }
}

extension View {
    func _rowSelectionKeys(_ selection: _ListSelection?, rows: [AnyHashable],
                           cursor: Binding<RowSelectionCursor>, scroll: ScrollViewProxy,
                           onFocus: @escaping (Bool) -> Void = { _ in }) -> some View {
        modifier(RowSelectionKeys(selection: selection, rows: rows, cursor: cursor, scroll: scroll, onFocus: onFocus))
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
    var listEdits: ListEdits { get }
}

extension ForEach: _ListForEach where Content: View {
    fileprivate var listEdits: ListEdits { (_moveRows, _deleteRows, _insertRows) }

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

private protocol _ListOutline { var listNodes: [_OutlineNode] { get } }
extension OutlineGroup: _ListOutline { fileprivate var listNodes: [_OutlineNode] { nodes } }

/// Where a row is in a tree, and whether what is inside it shows; `nil` when it holds nothing.
private struct ListRowOutline {
    let id: AnyHashable
    let level: Int
    let isOpen: Bool?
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
private struct _CollapsibleHeader: View {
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
    }
}

/// Headers and footers are indexed along with rows. A data row keeps its factory until the viewport needs it.
private func listRows(of content: Any, expanded: Set<AnyHashable>) -> (rows: [ListRow], usesRowStyling: Bool) {
    var rows: [ListRow] = []
    var seen: [ListRow.ID: Int] = [:]
    var usesRowStyling = false
    var group = 0

    func add(_ makeView: @escaping () -> any View, tag: AnyHashable?, as kind: ListRow.Kind, move: ListRowMove? = nil,
             outline: ListRowOutline? = nil) {
        let key = ListRow.ID(kind: kind, tag: tag, occurrence: 0)
        let occurrence = seen[key, default: 0]
        seen[key] = occurrence + 1
        rows.append(ListRow(id: ListRow.ID(kind: kind, tag: tag, occurrence: occurrence), makeView: makeView, move: move,
                            outline: outline))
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
            for source in sources {
                let move = moveGroup.map { ListRowMove(group: $0, source: source.key) }
                add(made(source.makeView), tag: source.tag ?? inheritedTag, as: kind, move: move)
            }
        } else if let tree = value as? any _ListOutline, kind == .row {
            usesRowStyling = true
            func list(_ nodes: [_OutlineNode], level: Int) {
                for node in nodes {
                    let isOpen = expanded.contains(node.id)
                    add(made(node.view), tag: listTag(of: node.view()) ?? node.id, as: .row,
                        outline: ListRowOutline(id: node.id, level: level, isOpen: node.children == nil ? nil : isOpen))
                    if isOpen, let children = node.children { list(children(), level: level + 1) }
                }
            }
            list(tree.listNodes, level: 0)
        } else if let sequence = value as? any _ViewSequence {
            for (index, element) in sequence._sequence().enumerated() {
                visit(element.view, inheritedTag: element.id ?? inheritedTag, kind: kind,
                      path: path + [element.id ?? AnyHashable(index)], modify: modify)
            }
        } else if let section = value as? any _SectionView, kind == .row {
            usesRowStyling = true
            let parts = section._parts
            if let isExpanded = section._expansion, let header = parts.header as? any View {
                add({ _CollapsibleHeader(header: AnyView(header), isExpanded: isExpanded) }, tag: nil, as: .header)
                guard isExpanded.wrappedValue else { return }
            } else {
                visit(parts.header, kind: .header, path: path + ["header"], modify: modify)
            }
            visit(parts.content, path: path + ["content"], modify: modify)
            visit(parts.footer, kind: .footer, path: path + ["footer"], modify: modify)
        } else if value is any _OptionalListRow {
            if let wrapped = Mirror(reflecting: value).children.first?.value {
                visit(wrapped, inheritedTag: inheritedTag, kind: kind, path: path, modify: modify)
            }
        } else if let modified = value as? any _ModifiedSplit, let content = modified._splitContent {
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
            add(row, tag: kind == .row ? listTag(of: view) ?? inheritedTag : nil, as: kind)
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
    @Environment(\._listSettings) private var settings
    @Environment(\._isInSidebar) private var isInSidebar
    @Environment(\._tint) private var tint
    @Environment(\.defaultMinListRowHeight) private var minHeight
    @Environment(\.defaultMinListHeaderHeight) private var minHeaderHeight
    let scroll: ScrollViewProxy
    let viewport: ScrollGeometry
    /// Told how high the rows are, when the list goes on marking every other one below them.
    var onHeight: (Double) -> Void = { _ in }
    @State private var cursor = RowSelectionCursor()
    @State private var isFocused = false
    @State private var listIdentity = UUID()
    /// The elements of a tree whose contents show.
    @State private var expanded: Set<AnyHashable> = []

    public var body: some View {
        let listed = listRows(of: content, expanded: expanded)
        let all = selection == nil || settings.isSelectionDisabled ? [] : listed.rows.filter { $0.id.kind == .row }.compactMap(\.id.tag)
        let metrics = metrics
        let isLight = selection == nil && !listed.usesRowStyling && !alternates && settings.menu == nil
            && settings.primaryAction == nil
        // The list at the side of a window has no footers.
        let rows = metrics.isSidebar ? listed.rows.filter { $0.id.kind != .footer } : listed.rows
        return VirtualRows(rows: rows, viewport: viewport, topInset: metrics.top,
                           id: { $0.id }, scrollID: { $0.id.tag }) { row, index in
            let value = row.makeView()
            let decoration = _ListRowDecoration(of: value)
            if isLight, decoration.isEmpty, row.move == nil, row.outline == nil {
                AnyView(value)
                    .padding(.vertical, 4)
                    .frame(maxWidth: .infinity, minHeight: minRowHeight, alignment: .leading)
                    .fixedSize(horizontal: false, vertical: true)
                    .padding(.leading, metrics.leading)
                    .padding(.trailing, metrics.trailing)
                    .overlay(alignment: .bottom) {
                        if metrics.hasSeparators && index + 1 < rows.count {
                            Divider().padding(.leading, metrics.leading).padding(.trailing, metrics.separatorTrailing)
                        }
                    }
            } else {
                styledRow(row, view: AnyView(value), decoration: decoration, all: all, index: index, rows: rows)
            }
        }
        .padding(.top, metrics.top)
        .padding(.bottom, metrics.bottom)
        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { height in
            if alternates { onHeight(height - metrics.bottom) }
        }
        ._rowSelectionKeys(selection, rows: all, cursor: $cursor, scroll: scroll) { isFocused = $0 }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var metrics: _ListMetrics { _ListMetrics(style, isInSidebar: isInSidebar) }

    private var minRowHeight: Double { max(minHeight, metrics.rowHeight) }

    /// Whether a row is among the chosen ones.
    private func isChosen(_ row: ListRow) -> Bool {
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
                        if isOpen { expanded.remove(outline.id) } else { expanded.insert(outline.id) }
                    }
                    .accessibilityLabel(isOpen ? "Collapse" : "Expand")
            }
        }
        .frame(width: 13)
        // The arrow is before the margin of the rows and what is inside goes a step further each level.
        .padding(.leading, 2 + Double(outline.level) * 13)
        .padding(.trailing, -6)
    }

    /// The rows an action on `tag` is about: all the selected ones when it is one of them.
    private func targets(of tag: AnyHashable, in all: [AnyHashable]) -> Set<AnyHashable> {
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
        let isHeader = row.id.kind == .header
        let isFirst = index == 0, isSidebar = metrics.isSidebar
        return view.font(.system(size: 11, weight: .semibold))
            .foregroundStyle(HierarchicalShapeStyle.secondary)
            .frame(maxWidth: .infinity, minHeight: isSidebar ? 19 : max(28, minHeaderHeight ?? 0), alignment: .leading)
            .fixedSize(horizontal: false, vertical: true)
            .padding(.leading, metrics.leading - (isSidebar ? 2 : 0))
            .padding(.trailing, metrics.trailing)
            .overlay(alignment: .bottom) {
                if metrics.hasSeparators && index + 1 < rows.count {
                    Divider().padding(.leading, isFirst ? 0 : metrics.leading)
                        .padding(.trailing, isFirst ? 0 : metrics.separatorTrailing)
                }
            }
            .padding(.top, isHeader && !isFirst ? metrics.sectionGap : 0)
            // The first header is at the very top, with the room of the rows after it.
            .padding(.top, isFirst && !isSidebar ? -metrics.top : 0)
            .padding(.bottom, isFirst && !isSidebar ? metrics.top : 0)
    }

    @ViewBuilder private func styledRow(_ row: ListRow, view: AnyView, decoration: _ListRowDecoration,
                                        all: [AnyHashable], index: Int, rows: [ListRow]) -> some View {
        if row.id.kind != .row {
            heading(row, view, index: index, rows: rows)
        } else {
            let metrics = metrics
            let insets = decoration.insets ?? EdgeInsets(top: 4, leading: 0, bottom: 4, trailing: 0)
            let chosen = isChosen(row)
            let previous = index > 0 && isChosen(rows[index - 1])
            let next = index + 1 < rows.count && isChosen(rows[index + 1])
            let fill = metrics.selectionInset
            HStack(spacing: 0) {
                HStack(spacing: 0) {
                    if let outline = row.outline { disclosure(outline) }
                    HStack(spacing: 6) {
                        view
                        if let badge = decoration.badge {
                            Spacer(minLength: 0)
                            badge.font(.system(size: 11, weight: .medium))
                                .foregroundStyle(HierarchicalShapeStyle.secondary)
                                .padding(.horizontal, 6)
                                .frame(minWidth: 20, minHeight: 18)
                                .background(Capsule().fill(Color.primary.opacity(0.06)))
                        }
                    }
                    .padding(insets)
                    .padding(.leading, metrics.leading - fill)
                }
                .frame(maxWidth: .infinity, minHeight: minRowHeight, alignment: .leading)
                .fixedSize(horizontal: false, vertical: true)
                .contentShape(Rectangle())
                ._onPress {
                    if let selection, let tag = row.id.tag, !decoration.isSelectionDisabled, !settings.isSelectionDisabled { cursor.click(tag, in: all, selection: selection) }
                    if let action = settings.primaryAction, let tag = row.id.tag, cursor.isSecondClick(on: tag) {
                        action(targets(of: tag, in: all))
                    }
                }
                .modifier(_RowMenu(menu: settings.menu, items: { row.id.tag.map { targets(of: $0, in: all) } ?? [] }))

                if let move = row.move, move.group.perform != nil, !decoration.isMoveDisabled {
                    Image(systemName: "line.3.horizontal")
                        .foregroundStyle(.secondary)
                        .frame(width: 26, height: 24)
                        .accessibilityLabel("Reorder row")
                        ._onDragSource { _DragPayload(items: [ListDrag(list: listIdentity, group: move.group.token, source: move.source)]) }
                        ._pointerCursor(.openHand)
                }
            }
            .padding(.trailing, metrics.trailing - fill)
            .modifier(_SelectedRow(isSelected: chosen, isFocused: isFocused))
            // Selected rows one after another make a single shape.
            .background {
                _RowShape(radius: metrics.radius, top: !(chosen && previous), bottom: !(chosen && next))
                    .fill(chosen ? _RowSelection.fill(isFocused: isFocused, scheme, tint: decoration.tint ?? settings.itemTint ?? tint)
                          : alternates && !index.isMultiple(of: 2) ? _RowSelection.stripe(scheme) : Color.clear)
            }
            .overlay(alignment: .top) {
                separator(decoration.separator.top, decoration.separatorTint.top).padding(.horizontal, metrics.leading - fill)
            }
            .overlay(alignment: .bottom) {
                separator(decoration.separator.bottom, decoration.separatorTint.bottom,
                          isDefault: metrics.hasSeparators && !alternates && index + 1 < rows.count && !chosen && !next)
                    .padding(.leading, metrics.leading - fill)
                    .padding(.trailing, metrics.separatorTrailing - fill)
            }
            .padding(.horizontal, fill)
            .background(decoration.background ?? AnyView(EmptyView()))
            .tint(decoration.tint ?? settings.itemTint)
            .swipeable(decoration, delete: deletion(of: row, decoration))
            .overlay {
                if let move = row.move { ListDropZones(list: listIdentity, move: move) }
            }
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

    init(_ style: any ListStyle, isInSidebar: Bool) {
        isSidebar = style is SidebarListStyle || (isInSidebar && style is DefaultListStyle)
        if isSidebar {
            rowHeight = 28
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
            sectionGap = 0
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
struct _SelectedRow: ViewModifier {
    let isSelected: Bool
    let isFocused: Bool

    func body(content: Content) -> some View {
        let isMarked = isSelected && isFocused
        content
            .foregroundStyle(isMarked ? AnyShapeStyle(Color.white) : AnyShapeStyle(ForegroundStyle()))
            .environment(\.backgroundProminence, isMarked ? .increased : .standard)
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
private struct _RowMenu: ViewModifier {
    let menu: ((Set<AnyHashable>) -> AnyView)?
    let items: () -> Set<AnyHashable>

    func body(content: Content) -> some View {
        if let menu { content.contextMenu { menu(items()) } } else { content }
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

    /// Whether it comes from outside this list and there is something to take it.
    private func inserts(_ payload: _DragPayload) -> Bool {
        move.group.insert != nil && !(payload.items.first is ListDrag)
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
                accepts: { destination($0, edge: edge) != nil || inserts($0) },
                targeted: { active in
                    if active { marker = edge }
                    else if marker == edge { marker = nil }
                },
                moved: { _ in },
                perform: { payload, _ in
                    if inserts(payload), let insert = move.group.insert, let target = move.group.indices[move.source] {
                        return insert.perform(target + (edge == .bottom ? 1 : 0), payload)
                    }
                    guard let result = destination(payload, edge: edge) else { return false }
                    move.group.perform?(IndexSet(integer: result.source), result.offset)
                    return true
                }))
    }
}

private extension View {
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
