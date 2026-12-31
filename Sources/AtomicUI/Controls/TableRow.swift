import Foundation
import AtomicUniformTypeIdentifiers
@_spi(Host) import AtomicCore

/// What a table needs to draw one row, or the header of a section.
public struct _TableRowSpec<Value> {
    var value: Value?
    var id: AnyHashable
    var header: AnyView?
    /// The rows inside, for one that opens.
    var children: (() -> [_TableRowSpec<Value>])?
    var isExpanded: Binding<Bool>?
    var isSelectionDisabled = false
    /// What the modifiers of the row do to it, from the innermost one.
    var decorations: [(AnyView) -> AnyView] = []
    /// What the row carries when it is dragged.
    var dragged: [() -> [Any]] = []

    var isPlain: Bool { decorations.isEmpty }
    var isSelectable: Bool { header == nil && !isSelectionDisabled }

    func decorated(_ view: AnyView) -> AnyView { decorations.reduce(view) { $1($0) } }
}

/// Content representing rows within a table (`SwiftUI.TableRowContent`).
@MainActor @preconcurrency public protocol TableRowContent<TableRowValue> {
    associatedtype TableRowValue: Identifiable = TableRowBody.TableRowValue
    associatedtype TableRowBody: TableRowContent
    @TableRowBuilder<TableRowValue> var tableRowBody: TableRowBody { get }

    /// The rows this content stands for, in order.
    nonisolated func _tableRows() -> [_TableRowSpec<TableRowValue>]
}

nonisolated extension TableRowContent {
    public func _tableRows() -> [_TableRowSpec<TableRowValue>] {
        TableRowBody.self == Never.self ? [] : _connected(self).tableRowBody._tableRows() as? [_TableRowSpec<TableRowValue>] ?? []
    }
}

nonisolated extension TableRowContent where TableRowBody == Never {
    public var tableRowBody: Never { fatalError("\(Self.self) has no body") }
}

extension Never: TableRowContent {
    public typealias TableRowBody = Never
}

/// Rows made from the elements of a collection (`SwiftUI.DynamicTableRowContent`).
public protocol DynamicTableRowContent<TableRowValue>: TableRowContent {
    associatedtype Data: Collection
    var data: Data { get }
}

/// An individual row in a table (`SwiftUI.TableRow`).
public struct TableRow<Value: Identifiable>: _RemoveGlobalActorIsolation, TableRowContent {
    public typealias TableRowValue = Value
    public typealias TableRowBody = Never
    public let value: Value

    public init(_ value: Value) { self.value = value }

    public func _tableRows() -> [_TableRowSpec<Value>] { [_TableRowSpec(value: value, id: value.id)] }
}

/// A row that opens to show others inside (`SwiftUI.DisclosureTableRow`).
public struct DisclosureTableRow<Label: TableRowContent, Content: TableRowContent>: _RemoveGlobalActorIsolation, TableRowContent
where Label.TableRowValue == Content.TableRowValue {
    public typealias TableRowValue = Label.TableRowValue
    public typealias TableRowBody = Never
    let label: Label
    let content: Content
    private var isExpanded: Binding<Bool>?

    public init<Value>(_ value: Value, isExpanded: Binding<Bool>? = nil, @TableRowBuilder<Value> content: () -> Content)
    where Label == TableRow<Value>, Value == Content.TableRowValue {
        self.init(isExpanded: isExpanded, content: content) { TableRow(value) }
    }

    public init(isExpanded: Binding<Bool>? = nil, @TableRowBuilder<TableRowValue> content: () -> Content,
                @TableRowBuilder<TableRowValue> label: () -> Label) {
        self.label = label()
        self.content = content()
        self.isExpanded = isExpanded
    }

    public func _tableRows() -> [_TableRowSpec<TableRowValue>] {
        label._tableRows().map {
            var row = $0
            row.children = content._tableRows
            row.isExpanded = isExpanded
            return row
        }
    }
}

/// No rows (`SwiftUI.EmptyTableRowContent`).
public struct EmptyTableRowContent<Value: Identifiable>: _RemoveGlobalActorIsolation, TableRowContent {
    public typealias TableRowValue = Value
    public typealias TableRowBody = Never
    public init() {}
}

/// A row for each element of a collection (`SwiftUI.TableForEachContent`).
nonisolated public struct TableForEachContent<Data: RandomAccessCollection>: DynamicTableRowContent where Data.Element: Identifiable {
    public typealias TableRowValue = Data.Element
    public typealias TableRowBody = Never
    public let data: Data

    init(_ data: Data) { self.data = data }

    public func _tableRows() -> [_TableRowSpec<Data.Element>] { data.map { _TableRowSpec(value: $0, id: $0.id) } }
}

/// A row for each element of a tree, which opens to show those inside (`SwiftUI.TableOutlineGroupContent`).
public struct TableOutlineGroupContent<Data: RandomAccessCollection>: _RemoveGlobalActorIsolation, TableRowContent where Data.Element: Identifiable {
    public typealias TableRowValue = Data.Element
    public typealias TableRowBody = Never
    let data: Data
    let children: KeyPath<Data.Element, Data?>

    init(_ data: Data, children: KeyPath<Data.Element, Data?>) {
        self.data = data
        self.children = children
    }

    public func _tableRows() -> [_TableRowSpec<Data.Element>] { rows(data) }

    private func rows(_ data: Data) -> [_TableRowSpec<Data.Element>] {
        data.map { element in
            var row = _TableRowSpec(value: element, id: element.id)
            if let inside = element[keyPath: children] { row.children = { rows(inside) } }
            return row
        }
    }
}

/// The header of a section of rows (`SwiftUI.TableHeaderRowContent`).
public struct TableHeaderRowContent<Value: Identifiable, Content: View>: _RemoveGlobalActorIsolation, TableRowContent {
    public typealias TableRowValue = Value
    public typealias TableRowBody = Never
    let content: Content

    public func _tableRows() -> [_TableRowSpec<Value>] {
        [_TableRowSpec(value: nil, id: AnyHashable("header"), header: AnyView(content))]
    }
}

/// Several rows, one after another (`SwiftUI.TupleTableRowContent`).
public struct TupleTableRowContent<Value: Identifiable, T>: _RemoveGlobalActorIsolation, TableRowContent {
    public typealias TableRowValue = Value
    public typealias TableRowBody = Never
    public var value: T
    let rows: () -> [_TableRowSpec<Value>]

    public func _tableRows() -> [_TableRowSpec<Value>] { rows() }
}

/// Builds the rows of a table (`SwiftUI.TableRowBuilder`).
@resultBuilder
public struct TableRowBuilder<Value: Identifiable> {
    public static func buildExpression<C: TableRowContent>(_ content: C) -> C where Value == C.TableRowValue { content }

    public static func buildBlock() -> EmptyTableRowContent<Value> { EmptyTableRowContent() }

    public static func buildBlock<C: TableRowContent>(_ content: C) -> C where Value == C.TableRowValue { content }

    public static func buildBlock<each C: TableRowContent>(_ content: repeat each C)
    -> TupleTableRowContent<Value, (repeat each C)> {
        TupleTableRowContent(value: (repeat each content)) {
            var all: [_TableRowSpec<Value>] = []
            // `buildExpression` lets in only rows of these values.
            func add<R: TableRowContent>(_ rows: R) { all += rows._tableRows() as? [_TableRowSpec<Value>] ?? [] }
            repeat add(each content)
            return all
        }
    }

    public static func buildIf<C: TableRowContent>(_ content: C?) -> C? where Value == C.TableRowValue { content }

    public static func buildEither<T: TableRowContent, F: TableRowContent>(first: T) -> _ConditionalContent<T, F>
    where Value == T.TableRowValue, T.TableRowValue == F.TableRowValue { .init(storage: .trueContent(first)) }

    public static func buildEither<T: TableRowContent, F: TableRowContent>(second: F) -> _ConditionalContent<T, F>
    where Value == T.TableRowValue, T.TableRowValue == F.TableRowValue { .init(storage: .falseContent(second)) }

    public static func buildLimitedAvailability<C: TableRowContent>(_ content: C) -> TupleTableRowContent<Value, C>
    where Value == C.TableRowValue { TupleTableRowContent(value: content) { content._tableRows() } }
}

extension Optional: TableRowContent where Wrapped: TableRowContent {
    public typealias TableRowBody = Never
    public func _tableRows() -> [_TableRowSpec<Wrapped.TableRowValue>] { self?._tableRows() ?? [] }
}

extension _ConditionalContent: TableRowContent
where TrueContent: TableRowContent, FalseContent: TableRowContent,
      TrueContent.TableRowValue == FalseContent.TableRowValue {
    public typealias TableRowBody = Never
    public func _tableRows() -> [_TableRowSpec<TrueContent.TableRowValue>] {
        switch storage {
        case .trueContent(let content): content._tableRows()
        case .falseContent(let content): content._tableRows()
        }
    }
}

extension Group: TableRowContent where Content: TableRowContent {
    public typealias TableRowBody = Never

    public init<R>(@TableRowBuilder<R> content: () -> Content) where R == Content.TableRowValue {
        self.init(_content: content())
    }

    public func _tableRows() -> [_TableRowSpec<Content.TableRowValue>] { content._tableRows() }
}

extension ForEach: TableRowContent where Content: TableRowContent {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never

    public init<R>(_ data: Data, id: KeyPath<Data.Element, ID>,
                   @TableRowBuilder<R> content: @escaping (Data.Element) -> Content) where R == Content.TableRowValue {
        self.init(_data: data, id: id, content: content)
    }

    public init<R>(_ data: Data, @TableRowBuilder<R> content: @escaping (Data.Element) -> Content)
    where R == Content.TableRowValue, Data.Element: Identifiable, ID == Data.Element.ID {
        self.init(_data: data, id: \.id, content: content)
    }

    /// The rows for a range that does not change.
    public init<R>(_ data: Range<Int>, @TableRowBuilder<R> content: @escaping (Int) -> Content)
    where R == Content.TableRowValue, Data == Range<Int>, ID == Int {
        self.init(_data: data, id: \.self, content: content)
    }

    /// The element of each row, when the rows are of the elements themselves.
    public init(_ data: Data) where Data.Element: Identifiable, ID == Data.Element.ID, Content == TableRow<Data.Element> {
        self.init(_data: data, id: \.id) { TableRow($0) }
    }

    public func _tableRows() -> [_TableRowSpec<Content.TableRowValue>] { data.flatMap { content($0)._tableRows() } }
}

extension ForEach: DynamicTableRowContent where Content: TableRowContent {}

extension Section: TableRowContent
where Parent: TableRowContent, Content: TableRowContent, Footer: TableRowContent,
      Parent.TableRowValue == Content.TableRowValue, Footer.TableRowValue == Content.TableRowValue {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never

    public func _tableRows() -> [_TableRowSpec<Content.TableRowValue>] {
        let inside = content._tableRows
        var headers = header._tableRows()
        guard var first = headers.first else { return inside() + footer._tableRows() }
        // The section is known by its first row, so that it keeps its place when others change.
        first.id = AnyHashable([AnyHashable("section"), inside().first?.id ?? AnyHashable(0)])
        first.children = inside
        first.isExpanded = isExpanded
        headers[0] = first
        return headers + footer._tableRows()
    }

    public init<V, H: View>(@TableRowBuilder<V> content: () -> Content, @ViewBuilder header: () -> H)
    where Parent == TableHeaderRowContent<V, H>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(_header: TableHeaderRowContent(content: header()), content: content(), footer: EmptyTableRowContent())
    }

    public init<V>(_ titleKey: LocalizedStringKey, @TableRowBuilder<V> content: () -> Content)
    where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<V, S: StringProtocol>(_ title: S, @TableRowBuilder<V> content: () -> Content)
    where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(content: content) { Text(title) }
    }

    public init<V>(@TableRowBuilder<V> content: () -> Content)
    where Parent == EmptyTableRowContent<V>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(_header: EmptyTableRowContent(), content: content(), footer: EmptyTableRowContent())
    }

    public init<V, H: View>(isExpanded: Binding<Bool>, @TableRowBuilder<V> content: () -> Content,
                            @ViewBuilder header: () -> H)
    where Parent == TableHeaderRowContent<V, H>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(_header: TableHeaderRowContent(content: header()), content: content(), footer: EmptyTableRowContent(),
                  isExpanded: isExpanded)
    }

    public init<V>(_ titleKey: LocalizedStringKey, isExpanded: Binding<Bool>, @TableRowBuilder<V> content: () -> Content)
    where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(isExpanded: isExpanded, content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<V, S: StringProtocol>(_ title: S, isExpanded: Binding<Bool>, @TableRowBuilder<V> content: () -> Content)
    where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init(isExpanded: isExpanded, content: content) { Text(title) }
    }
}

// MARK: - Modifiers

/// Changes the rows of a table (`SwiftUI._TableRowContentModifier`).
@MainActor @preconcurrency public protocol _TableRowContentModifier {
    nonisolated func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int)
}

extension ModifiedContent: TableRowContent where Content: TableRowContent, Modifier: _TableRowContentModifier {
    public typealias TableRowValue = Content.TableRowValue
    public typealias TableRowBody = Never

    public func _tableRows() -> [_TableRowSpec<Content.TableRowValue>] {
        content._tableRows().enumerated().map { index, row in
            var row = row
            modifier._modify(&row, at: index)
            return row
        }
    }
}

extension ModifiedContent: DynamicTableRowContent where Content: DynamicTableRowContent, Modifier: _TableRowContentModifier {
    public typealias Data = Content.Data
    public var data: Content.Data { content.data }
}

/// Does something to the view of each row.
private struct _RowDecoration: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let decorate: (AnyView, Int) -> AnyView

    nonisolated func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) {
        let decorate = decorate
        row.decorations.append { decorate($0, index) }
    }
}

private struct _RowSelectionDisabled: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let isDisabled: Bool
    nonisolated func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) {
        row.isSelectionDisabled = row.isSelectionDisabled || isDisabled
    }
}

public struct _HoverTableRowModifier: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let action: (Bool) -> Void
    public init(action: @escaping (Bool) -> Void) { self.action = action }
    public func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) {
        let action = action
        row.decorations.append { AnyView($0.onHover(perform: action)) }
    }
}

public struct _ContextMenuTableRowModifier<MenuItems: View>: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let menuItems: MenuItems
    public init(menuItems: MenuItems) { self.menuItems = menuItems }
    public func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) {
        let menuItems = menuItems
        row.decorations.append { AnyView($0.contextMenu { menuItems }) }
    }
}

#if canImport(UniformTypeIdentifiers)
public struct ItemProviderTableRowModifier: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let provider: () -> NSItemProvider?
    public init(provider: @escaping () -> NSItemProvider?) { self.provider = provider }
    public func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) {
        let provider = provider
        row.dragged.append { provider().map { [$0] } ?? [] }
    }
}
#endif

private struct _DraggableTableRowModifier: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let payload: () -> [Any]
    func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) { row.dragged.append(payload) }
}

#if canImport(UniformTypeIdentifiers)
public struct OnInsertTableRowModifier: _RemoveGlobalActorIsolation, _TableRowContentModifier {
    let types: [UTType]
    let action: (Int, [NSItemProvider]) -> Void
    public init(types: [UTType], action: @escaping (Int, [NSItemProvider]) -> Void) {
        self.types = types
        self.action = action
    }
    public func _modify<Value>(_ row: inout _TableRowSpec<Value>, at index: Int) {
        let action = action, types = types
        row.decorations.append { view in
            AnyView(view.onDrop(of: types, isTargeted: nil) { providers in
                action(index, providers)
                return true
            })
        }
    }
}
#endif

nonisolated extension TableRowContent {
    fileprivate func decorated(_ decorate: @escaping (AnyView, Int) -> AnyView) -> some TableRowContent<TableRowValue> {
        ModifiedContent(content: self, modifier: _RowDecoration(decorate: decorate))
    }

    /// Opens a menu on the row (`SwiftUI.TableRowContent.contextMenu(menuItems:)`).
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M)
    -> ModifiedContent<Self, _ContextMenuTableRowModifier<M>> {
        ModifiedContent(content: self, modifier: _ContextMenuTableRowModifier(menuItems: menuItems()))
    }

    public func contextMenu<M: View, P: View>(@ViewBuilder menuItems: () -> M, @ViewBuilder preview: () -> P)
    -> ModifiedContent<Self, _ContextMenuTableRowModifier<M>> {
        // The Mac shows no preview beside a menu.
        contextMenu(menuItems: menuItems)
    }

    /// Hears when the pointer comes over the row and leaves (`SwiftUI.TableRowContent.onHover(perform:)`).
    public func onHover(perform action: @escaping (Bool) -> Void) -> some TableRowContent<TableRowValue> {
        ModifiedContent(content: self, modifier: _HoverTableRowModifier(action: action))
    }

    /// Keeps the row out of the selection (`SwiftUI.TableRowContent.selectionDisabled(_:)`).
    public func selectionDisabled(_ isDisabled: Bool = true) -> some TableRowContent<TableRowValue> {
        ModifiedContent(content: self, modifier: _RowSelectionDisabled(isDisabled: isDisabled))
    }

    #if canImport(UniformTypeIdentifiers)
    public func itemProvider(_ action: (() -> NSItemProvider?)?) -> ModifiedContent<Self, ItemProviderTableRowModifier> {
        ModifiedContent(content: self, modifier: ItemProviderTableRowModifier(provider: action ?? { nil }))
    }
    #endif

    /// Lets the row be dragged with `payload` (`SwiftUI.TableRowContent.draggable(_:)`).
    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some TableRowContent<TableRowValue> {
        ModifiedContent(content: self, modifier: _DraggableTableRowModifier { [payload()] })
    }

    /// Takes what is dropped on the row (`SwiftUI.TableRowContent.dropDestination(for:action:)`).
    public func dropDestination<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void)
    -> some TableRowContent<TableRowValue> {
        decorated { view, _ in
            AnyView(view.dropDestination(for: T.self) { items, _ in
                action(items)
                return !items.isEmpty
            })
        }
    }
}

#if canImport(UniformTypeIdentifiers)
nonisolated extension DynamicTableRowContent {
    /// Takes what is dropped between the rows (`SwiftUI.DynamicTableRowContent.onInsert(of:perform:)`).
    public func onInsert(of supportedContentTypes: [UTType], perform action: @escaping (Int, [NSItemProvider]) -> Void)
    -> ModifiedContent<Self, OnInsertTableRowModifier> {
        ModifiedContent(content: self, modifier: OnInsertTableRowModifier(types: supportedContentTypes, action: action))
    }
}
#endif

nonisolated extension DynamicTableRowContent {
    /// Takes what is dropped between the rows, and where
    /// (`SwiftUI.DynamicTableRowContent.dropDestination(for:action:)`).
    public func dropDestination<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping (Int, [T]) -> Void)
    -> some DynamicTableRowContent<TableRowValue> {
        ModifiedContent(content: self, modifier: _RowDecoration { view, index in
            AnyView(view.dropDestination(for: T.self) { items, _ in
                action(index, items)
                return !items.isEmpty
            })
        })
    }
}
