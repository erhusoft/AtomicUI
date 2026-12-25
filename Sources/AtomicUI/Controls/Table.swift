import Foundation
@_spi(Host) import AtomicCore

/// How a table sorts: which way each of its columns goes, and what a click on a header does.
struct _TableSort {
    /// The order a comparator is used in, when the table is sorted by it before anything else.
    let order: (Any) -> SortOrder?
    let click: (Any) -> Void

    init<Sort: SortComparator>(_ order: Binding<[Sort]>) {
        func same(_ a: Sort, _ b: Sort) -> Bool {
            var a = a
            a.order = b.order
            return a == b
        }
        self.order = { column in
            guard let column = column as? Sort, let first = order.wrappedValue.first, same(first, column) else { return nil }
            return first.order
        }
        click = { column in
            guard var column = column as? Sort else { return }
            var all = order.wrappedValue
            if let first = all.first, same(first, column) {
                all[0].order = first.order == .forward ? .reverse : .forward
            } else {
                // The order there was still decides between rows that are the same in this column.
                all.removeAll { same($0, column) }
                column.order = .forward
                all.insert(column, at: 0)
            }
            order.wrappedValue = all
        }
    }
}

/// A container that presents rows of data arranged in columns (`SwiftUI.Table`). A click on a row selects it.
public struct Table<Value, Rows: TableRowContent, Columns: TableColumnContent>: _RemoveGlobalActorIsolation, View
where Value == Rows.TableRowValue, Rows.TableRowValue == Columns.TableRowValue {
    let rows: Rows
    let columns: Columns
    private let selection: _ListSelection?
    private let sort: _TableSort?
    private let customization: Binding<TableColumnCustomization<Value>>?
    @Environment(\._tint) private var tint
    @State private var isFocused = false
    @State private var rowsHeight = 0.0
    @State private var cursor = RowSelectionCursor()
    @State private var identity = UUID()
    @State private var viewport = ScrollGeometry()
    @State private var order: SortColumn?
    /// The rows with others inside that are open, for those that keep it themselves.
    @State private var expanded: Set<AnyHashable> = []
    /// The widths given to the columns by dragging the edges of their headers.
    @State private var widths: [Int: CGFloat] = [:]
    /// How far the columns are scrolled across.
    @State private var across: CGFloat = 0
    @State private var dragged: (column: Int, width: Double)?

    private struct SortColumn {
        let index: Int
        let ascending: Bool
    }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.tableStyle) private var style
    @Environment(\.font) private var font
    @Environment(\._scrollContentBackground) private var backgroundVisibility
    @Environment(\._listSettings) private var listSettings
    @Environment(\._scrollerGutter) private var gutter

    private init(_ rows: Rows, _ columns: Columns, _ selection: _ListSelection?, _ sort: _TableSort?,
                 _ customization: Binding<TableColumnCustomization<Value>>?) {
        self.rows = rows
        self.columns = columns
        self.selection = selection
        self.sort = sort
        self.customization = customization
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where Rows == TableForEachContent<Data>, Data.Element == Value {
        self.init(TableForEachContent(data), columns(), nil, nil, columnCustomization)
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        selection: Binding<Value.ID?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where Rows == TableForEachContent<Data>, Data.Element == Value {
        self.init(TableForEachContent(data), columns(), _ListSelection(one: selection), nil, columnCustomization)
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data,
        selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where Rows == TableForEachContent<Data>, Data.Element == Value {
        self.init(TableForEachContent(data), columns(), _ListSelection(several: selection), nil, columnCustomization)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where Rows == TableForEachContent<Data>, Data.Element == Value {
        self.init(TableForEachContent(data), columns(), nil, _TableSort(sortOrder), columnCustomization)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data,
        selection: Binding<Value.ID?>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where Rows == TableForEachContent<Data>, Data.Element == Value {
        self.init(TableForEachContent(data), columns(), _ListSelection(one: selection), _TableSort(sortOrder), columnCustomization)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data,
        selection: Binding<Set<Value.ID>>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where Rows == TableForEachContent<Data>, Data.Element == Value {
        self.init(TableForEachContent(data), columns(), _ListSelection(several: selection), _TableSort(sortOrder), columnCustomization)
    }

    public init(
        of valueType: Value.Type,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns,
        @TableRowBuilder<Value> rows: () -> Rows
    ) {
        self.init(rows(), columns(), nil, nil, columnCustomization)
    }

    public init(
        of valueType: Value.Type,
        selection: Binding<Value.ID?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns,
        @TableRowBuilder<Value> rows: () -> Rows
    ) {
        self.init(rows(), columns(), _ListSelection(one: selection), nil, columnCustomization)
    }

    public init(
        of valueType: Value.Type,
        selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns,
        @TableRowBuilder<Value> rows: () -> Rows
    ) {
        self.init(rows(), columns(), _ListSelection(several: selection), nil, columnCustomization)
    }

    public init<Sort: SortComparator>(
        of valueType: Value.Type = Value.self,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns,
        @TableRowBuilder<Value> rows: () -> Rows
    ) {
        self.init(rows(), columns(), nil, _TableSort(sortOrder), columnCustomization)
    }

    public init<Sort: SortComparator>(
        of valueType: Value.Type = Value.self,
        selection: Binding<Value.ID?>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns,
        @TableRowBuilder<Value> rows: () -> Rows
    ) {
        self.init(rows(), columns(), _ListSelection(one: selection), _TableSort(sortOrder), columnCustomization)
    }

    public init<Sort: SortComparator>(
        of valueType: Value.Type = Value.self,
        selection: Binding<Set<Value.ID>>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns,
        @TableRowBuilder<Value> rows: () -> Rows
    ) {
        self.init(rows(), columns(), _ListSelection(several: selection), _TableSort(sortOrder), columnCustomization)
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where Rows == TableOutlineGroupContent<Data>, Data.Element == Value {
        self.init(TableOutlineGroupContent(data, children: children), columns(), nil, nil, columnCustomization)
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        selection: Binding<Value.ID?>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where Rows == TableOutlineGroupContent<Data>, Data.Element == Value {
        self.init(TableOutlineGroupContent(data, children: children), columns(), _ListSelection(one: selection), nil, columnCustomization)
    }

    public init<Data: RandomAccessCollection>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        selection: Binding<Set<Value.ID>>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Never> columns: () -> Columns
    )
    where Rows == TableOutlineGroupContent<Data>, Data.Element == Value {
        self.init(TableOutlineGroupContent(data, children: children), columns(), _ListSelection(several: selection), nil, columnCustomization)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where Rows == TableOutlineGroupContent<Data>, Data.Element == Value {
        self.init(TableOutlineGroupContent(data, children: children), columns(), nil, _TableSort(sortOrder), columnCustomization)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        selection: Binding<Value.ID?>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where Rows == TableOutlineGroupContent<Data>, Data.Element == Value {
        self.init(TableOutlineGroupContent(data, children: children), columns(), _ListSelection(one: selection), _TableSort(sortOrder), columnCustomization)
    }

    public init<Data: RandomAccessCollection, Sort: SortComparator>(
        _ data: Data, children: KeyPath<Data.Element, Data?>,
        selection: Binding<Set<Value.ID>>,
        sortOrder: Binding<[Sort]>,
        columnCustomization: Binding<TableColumnCustomization<Value>>? = nil,
        @TableColumnBuilder<Value, Sort> columns: () -> Columns
    )
    where Rows == TableOutlineGroupContent<Data>, Data.Element == Value {
        self.init(TableOutlineGroupContent(data, children: children), columns(), _ListSelection(several: selection), _TableSort(sortOrder), columnCustomization)
    }

    private typealias Spec = _TableColumnSpec<Value>

    /// The columns that show, in the order the person gave them.
    private var specs: [Spec] {
        var specs = columns._tableColumns()
        guard let choices = customization?.wrappedValue else {
            return specs.filter { $0.defaultVisibility != .hidden }
        }
        specs = specs.filter { spec in
            let asked = spec.customizationID.map { choices[visibility: $0] } ?? .automatic
            return (asked == .automatic ? spec.defaultVisibility : asked) != .hidden
        }
        guard !choices.order.isEmpty else { return specs }
        func rank(_ spec: Spec) -> Int { spec.customizationID.flatMap { choices.order.firstIndex(of: $0) } ?? Int.max }
        return specs.enumerated().sorted { (rank($0.element), $0.offset) < (rank($1.element), $1.offset) }.map(\.element)
    }

    @Environment(\._isInMenu) private var isInMenu

    public var body: some View {
        if !isInMenu { GeometryReader { table(in: $0.size) }._expanding() }
    }

    @MainActor private func table(in size: CGSize) -> AnyView {
        let specs = specs
        let palette = _ControlPalette(scheme)
        let dark = scheme == .dark
        let background = dark ? Color(white: 30.0 / 255.0) : Color.white
        let stripeColor = _RowSelection.stripe(scheme)
        let isBordered = style is BorderedTableStyle
        // How far from the edges the rows are, and the radius of their corners.
        let margin = isBordered ? 0.0 : 10
        // A table with a single column leaves more room above, as on the Mac.
        let rowsTop = isBordered ? 0.0 : specs.count == 1 ? 10 : 5, rowsBottom = isBordered ? 0.0 : 10
        let edge = isBordered ? 1.0 : 0
        let selection = listSettings.isSelectionDisabled ? nil : selection
        let all = rows._tableRows()
        func isChosen(_ entry: Entry) -> Bool { entry.row.value != nil && selection?.isSelected(entry.row.id) ?? false }
        let isOutline = all.contains { $0.children != nil }
        let listed = visible(sorted(all, by: specs), depth: 0)
        let selectable = selection == nil ? [] : listed.filter(\.row.isSelectable)
        let ids = selectable.map(\.row.id)
        // A row is found by the text of its first column that has some.
        let title: (Int) -> String? = { index in
            guard let value = selectable[index].row.value else { return nil }
            return specs.lazy.compactMap { typeSelectText(of: $0.cell(value)) }.first
        }
        let cursor = $cursor
        let canDrag = listed.contains { !$0.row.dragged.isEmpty }
        let alternates = listSettings.alternatesBackgrounds
            ?? (style as? BorderedTableStyle)?.alternatesRowBackgrounds
            ?? (style as? InsetTableStyle)?.alternatesRowBackgrounds ?? true
        // The bars beside the rows take their room from the columns.
        let visibleHeight = Double(size.height) - 2 * edge - (listSettings.hidesColumnHeaders ? 0 : 28)
        let limits = specs.enumerated().map { index, spec in
            TableColumnWidths.Limits(width: widths[index] ?? spec.width, min: spec.minWidth, max: spec.maxWidth,
                                     isFixed: widths[index] != nil || spec.isFixed)
        }
        func columnWidths(besideBar: Bool) -> TableColumnWidths {
            TableColumnWidths(limits, in: Double(size.width) - 2 * edge - (besideBar ? gutter : 0), margin: margin + 6)
        }
        // Until the rows are placed, each is taken to be of the usual height.
        let height = rowsHeight > 0 ? rowsHeight : rowsTop + 24 * Double(listed.count) + rowsBottom
        var hasBar = gutter > 0 && height > visibleHeight
        if !hasBar, gutter > 0, columnWidths(besideBar: false).scrolls { hasBar = height > visibleHeight - gutter }
        let columnWidths = columnWidths(besideBar: hasBar)
        let scrolls = columnWidths.scrolls
        // The rows are marked from side to side when there is more to see across.
        let inset = scrolls ? 0 : margin, radius = isBordered || scrolls ? 0.0 : 5
        return AnyView(
            VStack(alignment: .leading, spacing: 0) {
                if !listSettings.hidesColumnHeaders {
                    header(specs, columnWidths.columns, dark: dark)
                        .padding(.horizontal, margin)
                        .padding(.trailing, hasBar && !scrolls ? gutter : 0)
                        .frame(width: scrolls ? columnWidths.total : nil)
                        .offset(x: scrolls ? -across : 0)
                        .frame(minWidth: 0, maxWidth: .infinity, alignment: .leading)
                        ._clippedContainer()
                        .overlay(alignment: .bottom) { Divider() }
                }
                ScrollViewReader { proxy in
                    ScrollView(scrolls ? [.horizontal, .vertical] : .vertical) {
                        VirtualRows(rows: listed, viewport: viewport, id: { $0.id }, scrollID: { $0.row.id }) { entry, index in
                            if let heading = entry.row.header {
                                HStack(spacing: 4) {
                                    if let isExpanded = entry.row.isExpanded {
                                        _TableDisclosure(isExpanded: isExpanded)
                                    }
                                    heading.font(.system(size: 11, weight: .semibold))
                                        .foregroundColor(palette.secondaryText)
                                }
                                .padding(.horizontal, margin + 6)
                                .padding(.vertical, 5)
                                .frame(maxWidth: .infinity, alignment: .leading)
                                ._accessibilityRow()
                            } else if let value = entry.row.value {
                                let id = entry.row.id
                                let chosen = selection?.isSelected(id) ?? false
                                let stripe = index % 2 == 1 && alternates ? stripeColor : Color.clear
                                let drag = canDrag ? _DragRow(id: [AnyHashable(identity), entry.id]) {
                                    // All the selected rows go when it is one of them.
                                    (chosen ? listed.filter(isChosen) : [entry]).map { entry in
                                        .init(id: [AnyHashable(identity), entry.id], items: entry.row.dragged.flatMap { $0() }) { [] }
                                    }
                                } : nil
                                let content = HStack(spacing: TableColumnWidths.spacing - 12) {
                                    ForEach(Array(specs.enumerated()), id: \.offset) { column, spec in
                                        if column == 0 && isOutline {
                                            cell(HStack(spacing: 4) {
                                                _TableDisclosure(isExpanded: entry.row.children == nil ? nil : expansion(of: entry.row))
                                                spec.cell(value)
                                            }
                                            .padding(.leading, Double(entry.depth) * 16), spec, columnWidths.columns[column], drag: drag)
                                        } else {
                                            cell(spec.cell(value), spec, columnWidths.columns[column], drag: column == 0 ? drag : nil)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                                ._rowHeight(minimum: 24)
                                .padding(.horizontal, margin - inset)
                                .modifier(_SelectedRow(isSelected: chosen, isFocused: isFocused))
                                .background {
                                    let above = index > 0 && isChosen(listed[index - 1])
                                    let below = index + 1 < listed.count && isChosen(listed[index + 1])
                                    _RowShape(radius: radius, top: !(chosen && above), bottom: !(chosen && below))
                                        .fill(chosen ? _RowSelection.fill(isFocused: isFocused, scheme, tint: tint) : stripe)
                                }
                                .padding(.horizontal, inset)
                                ._accessibilityRow(isSelected: chosen, level: entry.depth, select: selection.flatMap { selection in
                                    entry.row.isSelectable ? { cursor.wrappedValue.click(id, in: ids, selection: selection) } : nil
                                })
                                ._onPress(isButton: false) {
                                    if let selection, entry.row.isSelectable {
                                        cursor.wrappedValue.click(id, in: ids, selection: selection)
                                    }
                                    if cursor.wrappedValue.isSecondClick(on: id) {
                                        listSettings.primaryAction?(targets(of: id, in: ids, selection))
                                    }
                                }
                                .modifier(_DraggedRow(row: drag))
                                if let menu = listSettings.menu {
                                    entry.row.decorated(AnyView(content.contextMenu { menu(targets(of: id, in: ids, selection)) }))
                                } else if entry.row.isPlain {
                                    content
                                } else {
                                    entry.row.decorated(AnyView(content))
                                }
                            }
                        }
                        .padding(.top, rowsTop)
                        .padding(.bottom, rowsBottom)
                        .frame(width: scrolls ? columnWidths.total : nil, alignment: .leading)
                        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { rowsHeight = $0 }
                        ._rowSelectionKeys(selection, rows: ids, cursor: cursor, scroll: proxy, title: title) { isFocused = $0 }
                        ._accessibilityContainer(.list)
                    }
                    .background(alignment: .top) {
                        if alternates {
                            _EmptyStripes(firstIndex: listed.count, height: 24, inset: inset, radius: radius)
                                .fill(stripeColor)
                                .padding(.top, max(0, rowsHeight - rowsBottom))
                        }
                    }
                    .defaultScrollAnchor(.topLeading, for: .alignment)
                    .transformEnvironment(\._scrollSettings) { $0.wheelLine = 24 }
                    ._observeScrollViewport { next in
                        if scrolls, across != next.contentOffset.x { across = next.contentOffset.x }
                        if shouldUpdateVirtualViewport(from: viewport, to: next) {
                            viewport = next
                        }
                    }
                }
            }
            .padding(isBordered ? 1 : 0)
            .background(backgroundVisibility == .hidden ? .clear : background)
            .overlay {
                if isBordered { Rectangle().strokeBorder(dark ? Color(white: 0.36) : Color(white: 0.753), lineWidth: 1) }
            }
        )
    }

    /// The rows an action on `id` is about: all the selected ones when it is one of them.
    private func targets(of id: AnyHashable, in ids: [AnyHashable], _ selection: _ListSelection?) -> Set<AnyHashable> {
        guard let selection, selection.isSelected(id) else { return [id] }
        return Set(ids.filter(selection.isSelected))
    }

    /// `drag` is the row it begins, whose drag shows only this cell.
    private func cell<V: View>(_ view: V, _ spec: Spec, _ width: Double, drag: _DragRow? = nil) -> some View {
        // A cell has one line unless it says other itself, whatever the table was told.
        view.lineLimit(1)
            .frame(width: width, alignment: Alignment(horizontal: spec.alignment.horizontal, vertical: .center))
            // As high as the row, which has this room around the cells.
            .padding(.vertical, drag == nil ? 0 : 4)
            .modifier(_RowPicture(row: drag, height: 24))
            .padding(.vertical, drag == nil ? 0 : -4)
            .padding(.horizontal, 6)
    }

    private func header(_ specs: [Spec], _ widths: [Double], dark: Bool) -> some View {
        HStack(spacing: TableColumnWidths.spacing - 12) {
            ForEach(Array(specs.enumerated()), id: \.offset) { index, spec in
                let ascending = isAscending(spec, index)
                // The arrow of the column that gives the order is at its end.
                let heading = HStack(spacing: 4) {
                    let title = spec.label.font(font ?? .system(size: 11, weight: ascending != nil ? .bold : dark ? .medium : .regular))
                    if let ascending {
                        title.frame(maxWidth: .infinity, alignment: Alignment(horizontal: spec.alignment.horizontal, vertical: .center))
                        Image(systemName: ascending ? "chevron.up" : "chevron.down")
                            .font(.system(size: 9, weight: .semibold))
                            .foregroundStyle(HierarchicalShapeStyle.secondary)
                    } else {
                        title
                    }
                }
                .padding(.leading, 2)
                Group {
                    if sort == nil ? spec.compare != nil : spec.comparator != nil {
                        Button {
                            if let sort, let comparator = spec.comparator {
                                sort.click(comparator)
                            } else {
                                order = SortColumn(index: index, ascending: order?.index != index || order?.ascending == false)
                            }
                        } label: {
                            cell(heading, spec, widths[index]).frame(height: 28)
                        }
                        .buttonStyle(.plain)
                    } else {
                        cell(heading, spec, widths[index])
                    }
                }
                .overlay(alignment: .trailing) {
                    if index == specs.count - 1 {
                        Color(white: dark ? 1 : 0, opacity: 0.10).frame(width: 1, height: 16).offset(x: -1)
                    }
                }
                .overlay(alignment: .leading) {
                    let line = Color(white: dark ? 1 : 0, opacity: 0.10).frame(width: 1, height: 16)
                    if index == 0 {
                        line.frame(width: 7).offset(x: -6)
                    } else {
                        line
                            .frame(width: 7, height: 28)
                            .contentShape(Rectangle())
                            ._onPointerDrag(onStart: { point, _ in
                                dragged = (index - 1, widths[index - 1] - Double(point.x))
                            }) { point, _ in
                                if let dragged { resize(dragged.column, to: dragged.width + point.x, specs) }
                            }
                            ._pointerCursor(.resizeLeftRight)
                            .offset(x: -6)
                    }
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .frame(height: 28)
        ._accessibilityContainer(.group)
        .modifier(_TableHeaderMenu(columns: columns._tableColumns().compactMap { spec in
            spec.customizationID.map { ($0, spec.label, spec.defaultVisibility) }
        }, customization: customization))
    }

    private func resize(_ column: Int, to width: Double, _ specs: [Spec]) {
        guard specs.indices.contains(column) else { return }
        let spec = specs[column]
        // A column with a width of its own keeps it.
        if spec.isFixed { return }
        widths[column] = min(max(width.rounded(), spec.minWidth ?? 10), spec.maxWidth ?? .infinity)
    }

    private func isAscending(_ spec: Spec, _ index: Int) -> Bool? {
        if let sort { return spec.comparator.flatMap(sort.order).map { $0 == .forward } }
        return order?.index == index ? order?.ascending : nil
    }

    private struct Entry: Identifiable {
        let row: _TableRowSpec<Value>
        let depth: Int
        var id: AnyHashable { row.header == nil ? row.id : AnyHashable([row.id, "header" as AnyHashable]) }
    }

    /// The rows that show, with those inside the ones that are open.
    private func visible(_ rows: [_TableRowSpec<Value>], depth: Int) -> [Entry] {
        rows.flatMap { row -> [Entry] in
            guard let children = row.children else { return [Entry(row: row, depth: depth)] }
            let isOpen = row.header != nil ? row.isExpanded?.wrappedValue ?? true : expansion(of: row).wrappedValue
            return [Entry(row: row, depth: depth)]
                + (isOpen ? visible(children(), depth: row.header == nil ? depth + 1 : depth) : [])
        }
    }

    private func expansion(of row: _TableRowSpec<Value>) -> Binding<Bool> {
        let expanded = $expanded, id = row.id
        return row.isExpanded ?? Binding(get: { expanded.wrappedValue.contains(id) }, set: {
            if $0 { expanded.wrappedValue.insert(id) } else { expanded.wrappedValue.remove(id) }
        })
    }

    private func sorted(_ rows: [_TableRowSpec<Value>], by specs: [Spec]) -> [_TableRowSpec<Value>] {
        guard sort == nil, let order, specs.indices.contains(order.index), let compare = specs[order.index].compare,
              rows.allSatisfy({ $0.value != nil }) else { return rows }
        let direction: ComparisonResult = order.ascending ? .orderedAscending : .orderedDescending
        return rows.sorted { compare($0.value!, $1.value!) == direction }
    }
}

/// The triangle that opens a row, or the room it takes in a row without others inside.
private struct _TableDisclosure: _RemoveGlobalActorIsolation, View {
    let isExpanded: Binding<Bool>?

    var body: some View {
        Group {
            if let isExpanded {
                Image(systemName: isExpanded.wrappedValue ? "chevron.down" : "chevron.right")
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(HierarchicalShapeStyle.secondary)
                    .frame(width: 12, height: 14)
                    .contentShape(Rectangle())
                    ._onPress { isExpanded.wrappedValue.toggle() }
                    ._accessibilityToggle(.disclosure, isOn: isExpanded.wrappedValue)
            } else {
                Color.clear
            }
        }
        .frame(width: 12, height: 14)
    }
}

/// The menu of the headers, to show and hide the columns that can be.
private struct _TableHeaderMenu<Value: Identifiable>: _RemoveGlobalActorIsolation, ViewModifier {
    let columns: [(id: String, label: AnyView, visibility: Visibility)]
    let customization: Binding<TableColumnCustomization<Value>>?

    func body(content: Content) -> some View {
        if let customization, !columns.isEmpty {
            content.contentShape(Rectangle()).contextMenu {
                ForEach(columns, id: \.id) { column in
                    Toggle(isOn: Binding(get: {
                        let asked = customization.wrappedValue[visibility: column.id]
                        return (asked == .automatic ? column.visibility : asked) != .hidden
                    }, set: { customization.wrappedValue[visibility: column.id] = $0 ? .visible : .hidden })) { column.label }
                }
            }
        } else {
            content
        }
    }
}
