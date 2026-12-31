import Foundation
@_spi(Host) import AtomicCore

/// The alignment of content within a table column (`SwiftUI.TableColumnAlignment`).
public struct TableColumnAlignment: Hashable, Sendable {
    private enum Side: Hashable { case automatic, leading, center, trailing }
    private let side: Side

    public static let automatic = TableColumnAlignment(side: .automatic)
    public static let leading = TableColumnAlignment(side: .leading)
    public static let center = TableColumnAlignment(side: .center)
    public static let trailing = TableColumnAlignment(side: .trailing)
    /// Numbers line up at the trailing side.
    public static let numeric = TableColumnAlignment(side: .trailing)
    public static func numeric(_ numberingSystem: Locale.NumberingSystem) -> TableColumnAlignment { numeric }

    var horizontal: HorizontalAlignment {
        switch side {
        case .automatic, .leading: .leading
        case .center: .center
        case .trailing: .trailing
        }
    }
}

/// Content representing a column in a table (`SwiftUI.TableColumnContent`).
@MainActor @preconcurrency public protocol TableColumnContent<TableRowValue, TableColumnSortComparator> {
    associatedtype TableRowValue: Identifiable
    associatedtype TableColumnSortComparator: SortComparator
    associatedtype TableColumnBody: TableColumnContent
    @TableColumnBuilder<TableRowValue, TableColumnSortComparator> var tableColumnBody: TableColumnBody { get }

    /// The columns this content stands for, in order.
    nonisolated func _tableColumns() -> [_TableColumnSpec<TableRowValue>]
}

nonisolated extension TableColumnContent {
    /// Those of the body, for content written with others.
    public func _tableColumns() -> [_TableColumnSpec<TableRowValue>] {
        TableColumnBody.self == Never.self ? [] : _connected(self).tableColumnBody._tableColumns() as? [_TableColumnSpec<TableRowValue>] ?? []
    }
}

nonisolated extension TableColumnContent where TableColumnBody == Never {
    public var tableColumnBody: Never { fatalError("\(Self.self) has no body") }
}

extension Never: @retroactive SortComparator {
    public var order: SortOrder {
        get { fatalError("There is no value of Never") }
        set {}
    }
    public func compare(_ lhs: Never, _ rhs: Never) -> ComparisonResult {}
}

extension Never: TableColumnContent {
    public typealias TableRowValue = Never
    public typealias TableColumnSortComparator = Never
    public typealias TableColumnBody = Never
}

/// What a table needs to draw one column.
public struct _TableColumnSpec<RowValue> {
    var label: AnyView
    var alignment = TableColumnAlignment.automatic
    /// The width it asks for, and whether it keeps it whatever the room is.
    var width: CGFloat?
    var isFixed = false
    var minWidth: CGFloat?
    var maxWidth: CGFloat?
    var cell: (RowValue) -> AnyView
    var compare: ((RowValue, RowValue) -> ComparisonResult)?
    /// What the order of the table gets when its header is clicked.
    var comparator: Any?
    var customizationID: String?
    var defaultVisibility = Visibility.automatic
}

/// A column in a table view (`SwiftUI.TableColumn`).
public struct TableColumn<RowValue: Identifiable, Sort: SortComparator, Content: View, Label: View>: _RemoveGlobalActorIsolation, TableColumnContent {
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort
    public typealias TableColumnBody = Never

    let label: Label
    let content: (RowValue) -> Content
    private var alignment = TableColumnAlignment.automatic
    private var width: CGFloat?
    private var isFixed = false
    private var limits: (min: CGFloat?, max: CGFloat?) = (nil, nil)
    private var comparator: Sort?
    private var compare: ((RowValue, RowValue) -> ComparisonResult)?

    fileprivate init(label: Label, comparator: Sort?, compare: ((RowValue, RowValue) -> ComparisonResult)? = nil,
                     content: @escaping (RowValue) -> Content) {
        self.label = label
        self.comparator = comparator
        self.compare = compare
        self.content = content
    }

    public func _tableColumns() -> [_TableColumnSpec<RowValue>] {
        let content = content
        return [_TableColumnSpec(label: AnyView(label), alignment: alignment, width: width, isFixed: isFixed, minWidth: limits.min,
                                 maxWidth: limits.max, cell: { AnyView(content($0)) }, compare: compare,
                                 comparator: comparator)]
    }

    /// Uses a row property to sort this column when its header is clicked.
    public func sortBy<Value: Comparable>(_ keyPath: KeyPath<RowValue, Value>) -> TableColumn {
        var column = self
        column.compare = { lhs, rhs in _compare(lhs[keyPath: keyPath], rhs[keyPath: keyPath]) }
        return column
    }

    /// Keeps the column `width` points wide, or lets it share the room with `nil`.
    public func width(_ width: CGFloat?) -> TableColumn {
        var column = self
        column.width = width
        column.isFixed = width != nil
        return column
    }

    /// Lets the column take from `min` to `max` points; `ideal` is what it takes when nothing else is said
    /// (`SwiftUI.TableColumn.width(min:ideal:max:)`).
    public func width(min: CGFloat? = nil, ideal: CGFloat? = nil, max: CGFloat? = nil) -> TableColumn {
        var column = self
        column.width = ideal
        column.isFixed = false
        column.limits = (min, max)
        return column
    }
}

private func _compare<V: Comparable>(_ a: V, _ b: V) -> ComparisonResult {
    a < b ? .orderedAscending : b < a ? .orderedDescending : .orderedSame
}

/// Key paths written in the code of an app hold nothing that threads could fight over, and Foundation asks for that.
private func _sendable<Root, Value>(_ path: KeyPath<Root, Value>) -> any KeyPath<Root, Value> & Sendable {
    unsafeBitCast(path, to: (any KeyPath<Root, Value> & Sendable).self)
}

extension TableColumn where Label == Text {
    public var title: Text { label }
}

extension TableColumn where Sort == Never, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: nil, content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: nil, content: content)
    }

    public init(
        _ text: Text, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: nil, content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, alignment: TableColumnAlignment, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: nil, content: content)
        self.alignment = alignment
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, alignment: TableColumnAlignment, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: nil, content: content)
        self.alignment = alignment
    }

    public init(
        _ text: Text, alignment: TableColumnAlignment, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: nil, content: content)
        self.alignment = alignment
    }
}

extension TableColumn where Sort == Never, Content == Text, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>
    ) {
        self.init(label: Text(titleKey), comparator: nil, compare: { _compare($0[keyPath: value], $1[keyPath: value]) }) { Text($0[keyPath: value]) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String>
    ) {
        self.init(label: Text(title), comparator: nil, compare: { _compare($0[keyPath: value], $1[keyPath: value]) }) { Text($0[keyPath: value]) }
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, String>
    ) {
        self.init(label: text, comparator: nil, compare: { _compare($0[keyPath: value], $1[keyPath: value]) }) { Text($0[keyPath: value]) }
    }

    /// Displays and sorts by the value of each row, without requiring a custom cell.
    @_disfavoredOverload
    public init<Value: Comparable>(_ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Value>) {
        self.init(label: Text(titleKey), comparator: nil, compare: { _compare($0[keyPath: value], $1[keyPath: value]) }) {
            Text(String(describing: $0[keyPath: value]))
        }
    }
}

extension TableColumn where RowValue == Sort.Compared, Label == Text {
    public init(
        _ titleKey: LocalizedStringKey, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: comparator, content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: comparator, content: content)
    }

    public init(
        _ text: Text, sortUsing comparator: Sort, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: comparator, content: content)
    }
}

extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    public init<V: Comparable>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: KeyPathComparator(_sendable(value)), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V: Comparable>(
        _ title: S, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: KeyPathComparator(_sendable(value)), content: content)
    }

    public init<V: Comparable>(
        _ text: Text, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: KeyPathComparator(_sendable(value)), content: content)
    }

    public init<V, C: SortComparator>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V>, comparator: C, @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        self.init(label: Text(titleKey), comparator: KeyPathComparator(_sendable(value), comparator: comparator), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V, C: SortComparator>(
        _ title: S, value: KeyPath<RowValue, V>, comparator: C, @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        self.init(label: Text(title), comparator: KeyPathComparator(_sendable(value), comparator: comparator), content: content)
    }

    public init<V, C: SortComparator>(
        _ text: Text, value: KeyPath<RowValue, V>, comparator: C, @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared {
        self.init(label: text, comparator: KeyPathComparator(_sendable(value), comparator: comparator), content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(label: Text(titleKey), comparator: KeyPathComparator(_sendable(value), comparator: comparator)) { Text($0[keyPath: value]) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(label: Text(title), comparator: KeyPathComparator(_sendable(value), comparator: comparator)) { Text($0[keyPath: value]) }
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(label: text, comparator: KeyPathComparator(_sendable(value), comparator: comparator)) { Text($0[keyPath: value]) }
    }
}

#if canImport(ObjectiveC)
extension TableColumn where RowValue: NSObject, Sort == SortDescriptor<RowValue>, Label == Text {
    public init<V: Comparable>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V: Comparable>(
        _ title: S, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init<V: Comparable>(
        _ text: Text, value: KeyPath<RowValue, V>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Bool>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Bool>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, Bool>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init<V: Comparable>(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, V?>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V: Comparable>(
        _ title: S, value: KeyPath<RowValue, V?>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init<V: Comparable>(
        _ text: Text, value: KeyPath<RowValue, V?>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, Bool?>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, Bool?>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, Bool?>, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: SortDescriptor(_sendable(value)), content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: SortDescriptor(_sendable(value), comparator: comparator), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: SortDescriptor(_sendable(value), comparator: comparator), content: content)
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: SortDescriptor(_sendable(value), comparator: comparator), content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(titleKey), comparator: SortDescriptor(_sendable(value), comparator: comparator), content: content)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: Text(title), comparator: SortDescriptor(_sendable(value), comparator: comparator), content: content)
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard, @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init(label: text, comparator: SortDescriptor(_sendable(value), comparator: comparator), content: content)
    }

    public init(
        _ titleKey: LocalizedStringKey, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(titleKey, value: value, comparator: comparator) { Text($0[keyPath: value]) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, value: KeyPath<RowValue, String>, comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(title, value: value, comparator: comparator) { Text($0[keyPath: value]) }
    }

    public init(
        _ text: Text, value: KeyPath<RowValue, String>, comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init(text, value: value, comparator: comparator) { Text($0[keyPath: value]) }
    }
}

// The same, with a title that knows where it is translated.
extension TableColumn where RowValue : NSObject, Sort == SortDescriptor<RowValue>, Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Bool>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Bool?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Double>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Double?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Float>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Float?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Date>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Date?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UUID>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UUID?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator)
    }
}
#endif

/// The columns of `content`, changed.
private struct _ModifiedTableColumn<Base: TableColumnContent>: _RemoveGlobalActorIsolation, TableColumnContent {
    typealias TableRowValue = Base.TableRowValue
    typealias TableColumnSortComparator = Base.TableColumnSortComparator
    typealias TableColumnBody = Never
    let base: Base
    let change: (inout _TableColumnSpec<Base.TableRowValue>) -> Void

    func _tableColumns() -> [_TableColumnSpec<Base.TableRowValue>] {
        base._tableColumns().map {
            var column = $0
            change(&column)
            return column
        }
    }
}

nonisolated extension TableColumnContent {
    /// Lines up the cells and the header of the column (`SwiftUI.TableColumnContent.alignment(_:)`).
    public func alignment(_ alignment: TableColumnAlignment)
    -> some TableColumnContent<TableRowValue, TableColumnSortComparator> {
        _ModifiedTableColumn(base: self) { $0.alignment = alignment }
    }

    /// Whether the column shows until the person says otherwise (`SwiftUI.TableColumnContent.defaultVisibility(_:)`).
    public func defaultVisibility(_ visibility: Visibility)
    -> some TableColumnContent<TableRowValue, TableColumnSortComparator> {
        _ModifiedTableColumn(base: self) { $0.defaultVisibility = visibility }
    }

    /// Names the column in what the person chose about the table (`SwiftUI.TableColumnContent.customizationID(_:)`).
    public func customizationID(_ id: String) -> some TableColumnContent<TableRowValue, TableColumnSortComparator> {
        _ModifiedTableColumn(base: self) { $0.customizationID = id }
    }

    /// Keeps the person from changing parts of the column
    /// (`SwiftUI.TableColumnContent.disabledCustomizationBehavior(_:)`).
    public func disabledCustomizationBehavior(_ behavior: TableColumnCustomizationBehavior)
    -> some TableColumnContent<TableRowValue, TableColumnSortComparator> {
        _ModifiedTableColumn(base: self) {
            if behavior.contains(.resize) { $0.isFixed = true }
            if behavior.contains(.visibility) { $0.customizationID = nil }
        }
    }
}

// MARK: - Builder

/// Several columns, one after another (`SwiftUI.TupleTableColumnContent`).
public struct TupleTableColumnContent<RowValue: Identifiable, Sort: SortComparator, T>: _RemoveGlobalActorIsolation, TableColumnContent {
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort
    public typealias TableColumnBody = Never
    public var value: T
    let columns: () -> [_TableColumnSpec<RowValue>]

    public func _tableColumns() -> [_TableColumnSpec<RowValue>] { columns() }
}

/// Builds the columns of a table (`SwiftUI.TableColumnBuilder`).
@resultBuilder
public struct TableColumnBuilder<RowValue: Identifiable, Sort: SortComparator> {
    public static func buildExpression<Column: TableColumnContent>(_ column: Column) -> Column
    where RowValue == Column.TableRowValue, Sort == Column.TableColumnSortComparator { column }

    /// A column that does not sort goes with those that do.
    @_disfavoredOverload
    public static func buildExpression<Column: TableColumnContent>(_ column: Column) -> Column
    where RowValue == Column.TableRowValue, Column.TableColumnSortComparator == Never { column }

    public static func buildBlock<Column: TableColumnContent>(_ column: Column) -> Column
    where RowValue == Column.TableRowValue { column }

    public static func buildBlock<each Column: TableColumnContent>(_ column: repeat each Column)
    -> TupleTableColumnContent<RowValue, Sort, (repeat each Column)> {
        TupleTableColumnContent(value: (repeat each column)) {
            var all: [_TableColumnSpec<RowValue>] = []
            // `buildExpression` lets in only columns of rows like these.
            func add<C: TableColumnContent>(_ column: C) {
                all += column._tableColumns() as? [_TableColumnSpec<RowValue>] ?? []
            }
            repeat add(each column)
            return all
        }
    }

    public static func buildIf<C: TableColumnContent>(_ content: C?) -> C? where RowValue == C.TableRowValue { content }

    public static func buildEither<T: TableColumnContent, F: TableColumnContent>(first: T) -> _ConditionalContent<T, F>
    where RowValue == T.TableRowValue, T.TableRowValue == F.TableRowValue { .init(storage: .trueContent(first)) }

    public static func buildEither<T: TableColumnContent, F: TableColumnContent>(second: F) -> _ConditionalContent<T, F>
    where RowValue == T.TableRowValue, T.TableRowValue == F.TableRowValue { .init(storage: .falseContent(second)) }

    public static func buildLimitedAvailability<C: TableColumnContent>(_ content: C)
    -> TupleTableColumnContent<RowValue, Sort, C> where RowValue == C.TableRowValue {
        TupleTableColumnContent(value: content) { content._tableColumns() }
    }
}

extension Optional: TableColumnContent where Wrapped: TableColumnContent {
    public typealias TableRowValue = Wrapped.TableRowValue
    public typealias TableColumnSortComparator = Wrapped.TableColumnSortComparator
    public typealias TableColumnBody = Never
    public func _tableColumns() -> [_TableColumnSpec<Wrapped.TableRowValue>] { self?._tableColumns() ?? [] }
}

extension _ConditionalContent: TableColumnContent
where TrueContent: TableColumnContent, FalseContent: TableColumnContent,
      TrueContent.TableRowValue == FalseContent.TableRowValue {
    public typealias TableRowValue = TrueContent.TableRowValue
    public typealias TableColumnSortComparator = TrueContent.TableColumnSortComparator
    public typealias TableColumnBody = Never
    public func _tableColumns() -> [_TableColumnSpec<TrueContent.TableRowValue>] {
        switch storage {
        case .trueContent(let content): content._tableColumns()
        case .falseContent(let content): content._tableColumns()
        }
    }
}

extension Group: TableColumnContent where Content: TableColumnContent {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableColumnSortComparator = Content.TableColumnSortComparator
    public typealias TableColumnBody = Never

    public init<R, C>(@TableColumnBuilder<R, C> content: () -> Content)
    where R == Content.TableRowValue, C == Content.TableColumnSortComparator { self.init(_content: content()) }

    public func _tableColumns() -> [_TableColumnSpec<Content.TableRowValue>] { content._tableColumns() }
}

/// A column for each element of a collection (`SwiftUI.TableColumnForEach`).
public struct TableColumnForEach<Data: RandomAccessCollection, ID: Hashable, RowValue, Sort,
                                 Content: TableColumnContent>: _RemoveGlobalActorIsolation, TableColumnContent
where RowValue == Content.TableRowValue, Sort == Content.TableColumnSortComparator {
    public typealias TableRowValue = RowValue
    public typealias TableColumnSortComparator = Sort
    public typealias TableColumnBody = Never
    public var data: Data
    let content: (Data.Element) -> Content

    public init(_ data: Data, id: KeyPath<Data.Element, ID>,
                @TableColumnBuilder<RowValue, Sort> content: @escaping (Data.Element) -> Content) {
        self.data = data
        self.content = content
    }

    public init(_ data: Data, @TableColumnBuilder<RowValue, Sort> content: @escaping (Data.Element) -> Content)
    where Data.Element: Identifiable, ID == Data.Element.ID {
        self.init(data, id: \.id, content: content)
    }

    public func _tableColumns() -> [_TableColumnSpec<RowValue>] { data.flatMap { content($0)._tableColumns() } }
}

extension TableColumnForEach where Data == Range<Int>, ID == Int {
    /// A column for each number of a range that does not change.
    public init(_ data: Range<Int>, @TableColumnBuilder<RowValue, Sort> content: @escaping (Int) -> Content) {
        self.init(data, id: \.self, content: content)
    }
}

// MARK: - Customization

/// What the person chose about the columns of a table (`SwiftUI.TableColumnCustomization`).
public struct TableColumnCustomization<RowValue: Identifiable>: Equatable, Sendable, Codable {
    private var visibility: [String: Bool] = [:]
    /// The names of the columns that were moved, from first to last.
    var order: [String] = []

    public init() {}

    public subscript(visibility id: String) -> Visibility {
        get { visibility[id].map { $0 ? .visible : .hidden } ?? .automatic }
        set { visibility[id] = newValue == .automatic ? nil : newValue == .visible }
    }

    public mutating func resetOrder() { order = [] }
}

/// The parts of a column that the person can change (`SwiftUI.TableColumnCustomizationBehavior`).
public struct TableColumnCustomizationBehavior: OptionSet, Hashable, Sendable {
    public let rawValue: Int
    public init(rawValue: Int) { self.rawValue = rawValue }

    public static let reorder = TableColumnCustomizationBehavior(rawValue: 1 << 0)
    public static let resize = TableColumnCustomizationBehavior(rawValue: 1 << 1)
    public static let visibility = TableColumnCustomizationBehavior(rawValue: 1 << 2)
    public static var all: TableColumnCustomizationBehavior { [.reorder, .resize, .visibility] }
}
