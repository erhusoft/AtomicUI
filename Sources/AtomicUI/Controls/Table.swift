import Foundation
import AtomicCore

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
}

/// A column in a table view (`SwiftUI.TableColumn`).
public struct TableColumn<RowValue, Content: View>: TableColumnContent {
    public let title: Text
    public let alignment: TableColumnAlignment
    public let content: (RowValue) -> Content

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

// MARK: - TableColumnBuilder

public struct TupleTableColumnContent<RowValue, C0: TableColumnContent<RowValue>, C1: TableColumnContent<RowValue>>: TableColumnContent {
    public let c0: C0
    public let c1: C1

    public init(_ c0: C0, _ c1: C1) {
        self.c0 = c0
        self.c1 = c1
    }
}

@resultBuilder
public struct TableColumnBuilder<RowValue> {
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

/// A container that presents rows of data arranged in columns (`SwiftUI.Table`).
public struct Table<RowValue: Identifiable, Columns: TableColumnContent<RowValue>>: View {
    public let data: [RowValue]
    public let columns: Columns

    public init(
        _ data: [RowValue],
        @TableColumnBuilder<RowValue> columns: () -> Columns
    ) {
        self.data = data
        self.columns = columns()
    }

    public var body: AnyView {
        AnyView(
            VStack {
                Text("Table with \(data.count) rows")
            }
        )
    }
}
