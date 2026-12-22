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
public struct Table<Value, Rows: TableRowContent, Columns: TableColumnContent>: View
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
    @State private var viewport = ScrollGeometry()
    @State private var order: SortColumn?
    /// The rows with others inside that are open, for those that keep it themselves.
    @State private var expanded: Set<AnyHashable> = []
    /// The widths given to the columns by dragging the edges of their headers.
    @State private var widths: [Int: Double] = [:]
    @State private var shown: [Int: Double] = [:]
    @State private var dragged: (column: Int, width: Double)?

    private struct SortColumn {
        let index: Int
        let ascending: Bool
    }
    @Environment(\.colorScheme) private var scheme
    @Environment(\.tableStyle) private var style
    @Environment(\._scrollContentBackground) private var backgroundVisibility
    @Environment(\._listSettings) private var listSettings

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

    public var body: AnyView {
        let specs = specs
        let palette = _ControlPalette(scheme)
        let dark = scheme == .dark
        let background = dark ? Color(white: 30.0 / 255.0) : Color.white
        let stripeColor = _RowSelection.stripe(scheme)
        let isBordered = style is BorderedTableStyle
        // How far from the edges the rows are, and the radius of their corners.
        let margin = isBordered ? 0.0 : 10, radius = isBordered ? 0.0 : 5
        let rowsTop = isBordered ? 0.0 : 5
        let selection = listSettings.isSelectionDisabled ? nil : selection
        let all = rows._tableRows()
        func isChosen(_ entry: Entry) -> Bool { entry.row.value != nil && selection?.isSelected(entry.row.id) ?? false }
        let isOutline = all.contains { $0.children != nil }
        let listed = visible(sorted(all, by: specs), depth: 0)
        let ids = selection == nil ? [] : listed.compactMap { $0.row.isSelectable ? $0.row.id : nil }
        let cursor = $cursor
        let alternates = listSettings.alternatesBackgrounds
            ?? (style as? BorderedTableStyle)?.alternatesRowBackgrounds
            ?? (style as? InsetTableStyle)?.alternatesRowBackgrounds ?? true
        return AnyView(
            VStack(alignment: .leading, spacing: 0) {
                if !listSettings.hidesColumnHeaders {
                    header(specs, dark: dark)
                        .padding(.horizontal, margin)
                        .overlay(alignment: .bottom) { Divider() }
                }
                ScrollViewReader { proxy in
                    ScrollView {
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
                            } else if let value = entry.row.value {
                                let id = entry.row.id
                                let chosen = selection?.isSelected(id) ?? false
                                let stripe = index % 2 == 1 && alternates ? stripeColor : Color.clear
                                let content = HStack(spacing: 0) {
                                    ForEach(Array(specs.enumerated()), id: \.offset) { column, spec in
                                        if column == 0 && isOutline {
                                            cell(HStack(spacing: 4) {
                                                _TableDisclosure(isExpanded: entry.row.children == nil ? nil : expansion(of: entry.row))
                                                spec.cell(value)
                                            }
                                            .padding(.leading, Double(entry.depth) * 16), spec, column)
                                        } else {
                                            cell(spec.cell(value), spec, column)
                                        }
                                    }
                                }
                                .padding(.vertical, 4)
                                .modifier(_SelectedRow(isSelected: chosen, isFocused: isFocused))
                                .background {
                                    let above = index > 0 && isChosen(listed[index - 1])
                                    let below = index + 1 < listed.count && isChosen(listed[index + 1])
                                    _RowShape(radius: radius, top: !(chosen && above), bottom: !(chosen && below))
                                        .fill(chosen ? _RowSelection.fill(isFocused: isFocused, scheme, tint: tint) : stripe)
                                }
                                .padding(.horizontal, margin)
                                ._onPress {
                                    if let selection, entry.row.isSelectable {
                                        cursor.wrappedValue.click(id, in: ids, selection: selection)
                                    }
                                    if cursor.wrappedValue.isSecondClick(on: id) {
                                        listSettings.primaryAction?(targets(of: id, in: ids, selection))
                                    }
                                }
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
                        .onGeometryChange(for: Double.self) { Double($0.size.height) } action: { rowsHeight = $0 }
                        ._rowSelectionKeys(selection, rows: ids, cursor: cursor, scroll: proxy) { isFocused = $0 }
                    }
                    .background(alignment: .top) {
                        if alternates {
                            _EmptyStripes(firstIndex: listed.count, height: 24, inset: margin, radius: radius)
                                .fill(stripeColor)
                                .padding(.top, rowsHeight)
                        }
                    }
                    ._observeScrollViewport { next in
                        if shouldUpdateVirtualViewport(from: viewport, to: next) {
                            viewport = next
                        }
                    }
                }
            }
            .padding(isBordered ? 1 : 0)
            .background(backgroundVisibility == .hidden ? .clear : background)
            .overlay {
                if isBordered { Rectangle().stroke(dark ? Color(white: 0.36) : Color(white: 0.75), lineWidth: 1).padding(0.5) }
            }
        )
    }

    /// The rows an action on `id` is about: all the selected ones when it is one of them.
    private func targets(of id: AnyHashable, in ids: [AnyHashable], _ selection: _ListSelection?) -> Set<AnyHashable> {
        guard let selection, selection.isSelected(id) else { return [id] }
        return Set(ids.filter(selection.isSelected))
    }

    private func cell<V: View>(_ view: V, _ spec: Spec, _ index: Int) -> AnyView {
        let alignment = Alignment(horizontal: spec.alignment.horizontal, vertical: .center)
        if let width = widths[index] ?? spec.width {
            return AnyView(view.frame(width: width, alignment: alignment).padding(.horizontal, 6))
        }
        return AnyView(view.frame(minWidth: spec.minWidth, maxWidth: spec.maxWidth ?? .infinity, alignment: alignment)
            .padding(.horizontal, 6))
    }

    private func header(_ specs: [Spec], dark: Bool) -> some View {
        HStack(spacing: 0) {
            ForEach(Array(specs.enumerated()), id: \.offset) { index, spec in
                let ascending = isAscending(spec, index)
                // The arrow of the column that gives the order is at its end.
                let heading = HStack(spacing: 4) {
                    let title = spec.label.font(.system(size: 11, weight: ascending != nil ? .bold : dark ? .medium : .regular))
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
                            cell(heading, spec, index).frame(height: 28)
                        }
                        .buttonStyle(.plain)
                    } else {
                        cell(heading, spec, index)
                    }
                }
                .onGeometryChange(for: Double.self) { Double($0.size.width) - 12 } action: { shown[index] = $0 }
                .overlay(alignment: .leading) {
                    if index > 0 {
                        Color(white: dark ? 1 : 0, opacity: 0.10)
                            .frame(width: 1, height: 16)
                            .frame(width: 7, height: 28)
                            .contentShape(Rectangle())
                            ._onPointerDrag(onStart: { point, _ in
                                dragged = (index - 1, (shown[index - 1] ?? 0) - point.x)
                            }) { point, _ in
                                if let dragged { resize(dragged.column, to: dragged.width + point.x, specs) }
                            }
                            ._pointerCursor(.resizeLeftRight)
                            .offset(x: -6)
                    }
                }
                .overlay(alignment: .trailing) {
                    if index + 1 == specs.count {
                        Color(white: dark ? 1 : 0, opacity: 0.10).frame(width: 1, height: 16)
                    }
                }
            }
        }
        .frame(height: 28)
        .modifier(_TableHeaderMenu(columns: columns._tableColumns().compactMap { spec in
            spec.customizationID.map { ($0, spec.label, spec.defaultVisibility) }
        }, customization: customization))
    }

    private func resize(_ column: Int, to width: Double, _ specs: [Spec]) {
        guard specs.indices.contains(column) else { return }
        let spec = specs[column]
        // A column with a width of its own keeps it.
        if spec.width != nil && spec.minWidth == nil && spec.maxWidth == nil { return }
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
private struct _TableDisclosure: View {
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
            } else {
                Color.clear
            }
        }
        .frame(width: 12, height: 14)
    }
}

/// The menu of the headers, to show and hide the columns that can be.
private struct _TableHeaderMenu<Value: Identifiable>: ViewModifier {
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
