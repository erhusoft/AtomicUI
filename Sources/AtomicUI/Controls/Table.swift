import Foundation
@_spi(Host) import AtomicCore

// MARK: - TableColumnAlignment

/// The alignment of content within a table column (`SwiftUI.TableColumnAlignment`).
public enum TableColumnAlignment: Sendable, Equatable, Hashable {
    case leading
    case center
    case trailing
}

// MARK: - TableColumnContent Protocol & TableColumn

/// Content representing a column in a table (`SwiftUI.TableColumnContent`).
public protocol TableColumnContent<RowValue> {
    associatedtype RowValue

    /// The columns this content stands for, in order.
    func _tableColumns() -> [_TableColumnSpec<RowValue>]
}

extension TableColumnContent {
    public func _tableColumns() -> [_TableColumnSpec<RowValue>] { [] }
}

/// What a table needs to draw one column.
public struct _TableColumnSpec<RowValue> {
    public let title: Text
    public let alignment: TableColumnAlignment
    /// The width it keeps, or `nil` to share what the fixed columns leave.
    public let width: Double?
    public let cell: (RowValue) -> AnyView
    var compare: ((RowValue, RowValue) -> ComparisonResult)? = nil
}

/// A column in a table view (`SwiftUI.TableColumn`).
public struct TableColumn<RowValue, Content: View>: TableColumnContent {
    public let title: Text
    public let alignment: TableColumnAlignment
    public let content: (RowValue) -> Content
    private var fixedWidth: Double?
    private var compare: ((RowValue, RowValue) -> ComparisonResult)?

    public func _tableColumns() -> [_TableColumnSpec<RowValue>] {
        let content = content
        return [_TableColumnSpec(title: title, alignment: alignment, width: fixedWidth,
                                 cell: { AnyView(content($0)) }, compare: compare)]
    }

    /// Uses a row property to sort this column when its header is clicked.
    public func sortBy<Value: Comparable>(_ keyPath: KeyPath<RowValue, Value>) -> TableColumn {
        var column = self
        column.compare = { lhs, rhs in
            let a = lhs[keyPath: keyPath], b = rhs[keyPath: keyPath]
            if a < b { return .orderedAscending }
            if b < a { return .orderedDescending }
            return .orderedSame
        }
        return column
    }

    /// Keeps the column `width` points wide, or lets it share the room with `nil`.
    public func width(_ width: Double?) -> TableColumn {
        var column = self
        column.fixedWidth = width
        return column
    }

    /// Keeps the column at its ideal width, or the smallest one given (`SwiftUI.TableColumn.width(min:ideal:max:)`).
    public func width(min: Double? = nil, ideal: Double? = nil, max: Double? = nil) -> TableColumn {
        width(ideal ?? min ?? max)
    }

    public init<S: StringProtocol>(
        _ title: S,
        alignment: TableColumnAlignment = .leading,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.title = Text(title)
        self.alignment = alignment
        self.content = content
    }

    public init(
        _ titleKey: LocalizedStringKey,
        alignment: TableColumnAlignment = .leading,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.title = Text(titleKey)
        self.alignment = alignment
        self.content = content
    }
}

extension TableColumn where Content == Text {
    /// Displays and sorts by the value of each row, without requiring a custom cell.
    public init<S: StringProtocol, Value: Comparable>(
        _ title: S,
        value: KeyPath<RowValue, Value>,
        alignment: TableColumnAlignment = .leading
    ) {
        self.init(title, alignment: alignment) { Text(String(describing: $0[keyPath: value])) }
        self = sortBy(value)
    }

}

// MARK: - TableColumnBuilder

public struct TupleTableColumnContent<RowValue, C0: TableColumnContent<RowValue>, C1: TableColumnContent<RowValue>>: TableColumnContent {
    public let c0: C0
    public let c1: C1

    public init(_ c0: C0, _ c1: C1) {
        self.c0 = c0
        self.c1 = c1
    }

    public func _tableColumns() -> [_TableColumnSpec<RowValue>] {
        c0._tableColumns() + c1._tableColumns()
    }
}

@resultBuilder
public struct TableColumnBuilder<RowValue> {
    public static func buildExpression<C: TableColumnContent<RowValue>>(_ column: C) -> C {
        column
    }

    public static func buildBlock<C0: TableColumnContent<RowValue>, C1: TableColumnContent<RowValue>,
                                  C2: TableColumnContent<RowValue>>(_ c0: C0, _ c1: C1, _ c2: C2)
        -> TupleTableColumnContent<RowValue, TupleTableColumnContent<RowValue, C0, C1>, C2> {
        TupleTableColumnContent(TupleTableColumnContent(c0, c1), c2)
    }

    public static func buildBlock<C0: TableColumnContent<RowValue>, C1: TableColumnContent<RowValue>,
                                  C2: TableColumnContent<RowValue>, C3: TableColumnContent<RowValue>>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3
    ) -> TupleTableColumnContent<RowValue, TupleTableColumnContent<RowValue, C0, C1>,
                                 TupleTableColumnContent<RowValue, C2, C3>> {
        TupleTableColumnContent(TupleTableColumnContent(c0, c1), TupleTableColumnContent(c2, c3))
    }

    public static func buildBlock<C0: TableColumnContent<RowValue>, C1: TableColumnContent<RowValue>,
                                  C2: TableColumnContent<RowValue>, C3: TableColumnContent<RowValue>,
                                  C4: TableColumnContent<RowValue>>(
        _ c0: C0, _ c1: C1, _ c2: C2, _ c3: C3, _ c4: C4
    ) -> TupleTableColumnContent<RowValue, TupleTableColumnContent<RowValue, TupleTableColumnContent<RowValue, C0, C1>,
                                 TupleTableColumnContent<RowValue, C2, C3>>, C4> {
        TupleTableColumnContent(TupleTableColumnContent(TupleTableColumnContent(c0, c1), TupleTableColumnContent(c2, c3)), c4)
    }

    public static func buildBlock<C: TableColumnContent<RowValue>>(_ column: C) -> C {
        column
    }

    public static func buildBlock<C0: TableColumnContent<RowValue>, C1: TableColumnContent<RowValue>>(_ c0: C0, _ c1: C1) -> TupleTableColumnContent<RowValue, C0, C1> {
        TupleTableColumnContent(c0, c1)
    }
}

// MARK: - TableRowContent Protocol & TableRow

/// Content representing rows within a table (`SwiftUI.TableRowContent`).
public protocol TableRowContent<Value> {
    associatedtype Value
}

/// An individual row in a table (`SwiftUI.TableRow`).
public struct TableRow<Value: Identifiable>: TableRowContent {
    public let value: Value

    public init(_ value: Value) {
        self.value = value
    }
}

/// Empty row content for table (`SwiftUI.EmptyTableRowContent`).
public struct EmptyTableRowContent<Value>: TableRowContent {
    public init() {}
}

public struct TupleTableRowContent<Value, R0: TableRowContent<Value>, R1: TableRowContent<Value>>: TableRowContent {
    public let r0: R0
    public let r1: R1

    public init(_ r0: R0, _ r1: R1) {
        self.r0 = r0
        self.r1 = r1
    }
}

@resultBuilder
public struct TableRowBuilder<Value> {
    public static func buildBlock() -> EmptyTableRowContent<Value> {
        EmptyTableRowContent()
    }

    public static func buildBlock<R: TableRowContent<Value>>(_ row: R) -> R {
        row
    }

    public static func buildBlock<R0: TableRowContent<Value>, R1: TableRowContent<Value>>(_ r0: R0, _ r1: R1) -> TupleTableRowContent<Value, R0, R1> {
        TupleTableRowContent(r0, r1)
    }
}

// MARK: - TableStyle & Configurations

/// The properties of a table instance being styled (`SwiftUI.TableStyleConfiguration`).
public struct TableStyleConfiguration: @unchecked Sendable {
    public init() {}
}

/// A type that specifies the appearance and interaction of all tables within a view hierarchy (`SwiftUI.TableStyle`).
public protocol TableStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: TableStyleConfiguration) -> Self.Body
}

/// A table style with bordered cells (`SwiftUI.BorderedTableStyle`).
public struct BorderedTableStyle: TableStyle {
    public init() {}
    public func makeBody(configuration: TableStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A table style with inset styling (`SwiftUI.InsetTableStyle`).
public struct InsetTableStyle: TableStyle {
    public init() {}
    public func makeBody(configuration: TableStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

extension TableStyle where Self == BorderedTableStyle {
    public static var bordered: BorderedTableStyle { BorderedTableStyle() }
}

extension TableStyle where Self == InsetTableStyle {
    public static var inset: InsetTableStyle { InsetTableStyle() }
}

struct TableStyleKey: EnvironmentKey {
    static let defaultValue: any TableStyle = BorderedTableStyle()
}

extension EnvironmentValues {
    public var tableStyle: any TableStyle {
        get { self[TableStyleKey.self] }
        set { self[TableStyleKey.self] = newValue }
    }
}

extension View {
    public func tableStyle<S: TableStyle>(_ style: S) -> some View {
        environment(\.tableStyle, style)
    }
}

// MARK: - Table View

/// A table row content container whose rows are dynamically generated (`SwiftUI.DynamicTableRowContent`).
public protocol DynamicTableRowContent<TableRowValue>: TableRowContent where Value == TableRowValue {
    associatedtype TableRowValue: Identifiable
}

/// A modifier applied to table row content (`SwiftUI._TableRowContentModifier`).
public protocol _TableRowContentModifier {
    associatedtype Content: TableRowContent
    associatedtype Body: TableRowContent
    func body(content: Content) -> Body
}

/// A container that presents rows of data arranged in columns (`SwiftUI.Table`). A click on a row selects it.
public struct Table<RowValue: Identifiable, Columns: TableColumnContent<RowValue>>: View {
    public let data: [RowValue]
    public let columns: Columns
    private let selection: _ListSelection?
    @State private var cursor = RowSelectionCursor()
    @State private var viewport = ScrollGeometry()
    @State private var order: SortColumn?

    private struct SortColumn {
        let index: Int
        let ascending: Bool
    }
    @Environment(\.colorScheme) private var scheme

    public init(
        _ data: [RowValue],
        @TableColumnBuilder<RowValue> columns: () -> Columns
    ) {
        self.data = data
        self.columns = columns()
        self.selection = nil
    }

    public init(
        _ data: [RowValue],
        selection: Binding<RowValue.ID?>,
        @TableColumnBuilder<RowValue> columns: () -> Columns
    ) {
        self.data = data
        self.columns = columns()
        self.selection = _ListSelection(one: selection)
    }

    public init(
        _ data: [RowValue],
        selection: Binding<Set<RowValue.ID>>,
        @TableColumnBuilder<RowValue> columns: () -> Columns
    ) {
        self.data = data
        self.columns = columns()
        self.selection = _ListSelection(several: selection)
    }

    public var body: AnyView {
        let specs = columns._tableColumns()
        let palette = _ControlPalette(scheme)
        let dark = scheme == .dark
        let background = dark ? Color(white: 30.0 / 255.0) : Color.white
        let stripeColor = dark ? Color(white: 41.0 / 255.0) : Color(white: 244.0 / 255.0)
        let selection = selection
        let ordered = sortedRows(in: specs)
        let ids = selection == nil ? [] : ordered.map { AnyHashable($0.id) }
        let cursor = $cursor
        func cell<V: View>(_ view: V, _ spec: _TableColumnSpec<RowValue>) -> AnyView {
            let alignment: Alignment = switch spec.alignment {
            case .leading: .leading
            case .center: .center
            case .trailing: .trailing
            }
            if let width = spec.width {
                return AnyView(view.frame(width: width, alignment: alignment))
            }
            return AnyView(view.frame(maxWidth: .infinity, alignment: alignment))
        }
        return AnyView(
            VStack(alignment: .leading, spacing: 0) {
                HStack(spacing: 0) {
                    ForEach(Array(specs.enumerated()), id: \.offset) { index, spec in
                        let title = spec.title.font(.system(size: 11, weight: dark ? .medium : .regular))
                        let heading = HStack(spacing: 4) {
                            title
                            if order?.index == index {
                                Image(systemName: order?.ascending == true ? "chevron.up" : "chevron.down")
                                    .font(.system(size: 9, weight: .semibold))
                            }
                        }
                        Group {
                            if spec.compare != nil {
                                Button {
                                    order = SortColumn(index: index, ascending: order?.index != index || order?.ascending == false)
                                } label: {
                                    cell(heading, spec).frame(height: 28)
                                }
                                .buttonStyle(.plain)
                            } else {
                                cell(heading, spec)
                            }
                        }
                        .overlay(alignment: .leading) {
                            if index > 0 {
                                Color(white: dark ? 1 : 0, opacity: 0.10)
                                    .frame(width: 1, height: 16)
                                    .offset(x: -8)
                            }
                        }
                    }
                }
                .padding(.horizontal, 16)
                .frame(height: 28)
                Divider()
                ScrollViewReader { proxy in
                    ScrollView {
                        VirtualRows(rows: ordered, viewport: viewport, id: { $0.id }, scrollID: { AnyHashable($0.id) }) { row, index in
                            let id = selection == nil ? AnyHashable(row.id) : ids[index]
                            let chosen = selection?.isSelected(id) ?? false
                            let stripe = index % 2 == 1 ? stripeColor : Color.clear
                            HStack(spacing: 0) {
                                ForEach(Array(specs.enumerated()), id: \.offset) { _, spec in
                                    cell(spec.cell(row), spec)
                                }
                            }
                            .padding(.horizontal, 16)
                            .padding(.vertical, 4)
                            .background(chosen ? palette.rowSelection : stripe)
                            ._onPress {
                                if let selection { cursor.wrappedValue.click(id, in: ids, selection: selection) }
                            }
                        }
                        ._rowSelectionKeys(selection, rows: ids, cursor: cursor, scroll: proxy)
                    }
                    ._observeScrollViewport { next in
                        if shouldUpdateVirtualViewport(from: viewport, to: next) {
                            viewport = next
                        }
                    }
                }
            }
            .background(background)
        )
    }

    private func sortedRows(in specs: [_TableColumnSpec<RowValue>]) -> [RowValue] {
        guard let order, specs.indices.contains(order.index), let compare = specs[order.index].compare else { return data }
        let direction: ComparisonResult = order.ascending ? .orderedAscending : .orderedDescending
        return data.sorted { compare($0, $1) == direction }
    }
}
