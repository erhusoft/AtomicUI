import Foundation
@_spi(Host) import AtomicCore
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif

/// What people can do to the elements of a collection in a list (`SwiftUI.EditActions`).
public struct EditActions<Data>: OptionSet, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) { self.rawValue = rawValue }

    public static var all: EditActions<Data> { EditActions(rawValue: 3) }
}

extension EditActions where Data: RangeReplaceableCollection {
    /// Elements can be deleted.
    public static var delete: EditActions<Data> { EditActions(rawValue: 1) }
}

extension EditActions where Data: MutableCollection {
    /// Elements can be put in another order.
    public static var move: EditActions<Data> { EditActions(rawValue: 2) }
}

/// The view of an element of a collection that can be edited (`SwiftUI.EditableCollectionContent`).
public struct EditableCollectionContent<Content, Data> {
    let content: Content
}

extension EditableCollectionContent: View where Content: View {
    public var body: some View { content }
}

/// The positions of a collection with the identifier of what is in each (`SwiftUI.IndexedIdentifierCollection`).
public struct IndexedIdentifierCollection<Base: Collection, ID: Hashable>: Collection {
    public struct Element {
        let id: ID
        let index: Base.Index
    }

    public typealias Index = Base.Index

    let base: Base
    let id: KeyPath<Base.Element, ID>

    public var startIndex: Index { base.startIndex }
    public var endIndex: Index { base.endIndex }
    public subscript(position: Index) -> Element { Element(id: base[position][keyPath: id], index: position) }
    public func index(after i: Index) -> Index { base.index(after: i) }
}

extension IndexedIdentifierCollection: BidirectionalCollection where Base: BidirectionalCollection {
    public func index(before i: Index) -> Index { base.index(before: i) }
}

extension IndexedIdentifierCollection: RandomAccessCollection where Base: RandomAccessCollection {
    public func index(_ i: Index, offsetBy distance: Int) -> Index { base.index(i, offsetBy: distance) }
    public func distance(from start: Index, to end: Index) -> Int { base.distance(from: start, to: end) }
}

/// `elements` without the ones at `offsets`.
private func removing<C: Collection>(_ offsets: IndexSet, from elements: C) -> C? {
    func open<R: RangeReplaceableCollection>(_ collection: R) -> R {
        var rest = collection
        rest.remove(atOffsets: offsets)
        return rest
    }
    return (elements as? any RangeReplaceableCollection).flatMap { open($0) as? C }
}

extension ForEach {
    /// Shows a collection whose elements can be moved or deleted in a list
    /// (`SwiftUI.ForEach.init(_:id:editActions:content:)`).
    public init<C, R>(
        _ data: Binding<C>, id: KeyPath<C.Element, ID>, editActions: EditActions<C>,
        @ViewBuilder content: @escaping (Binding<C.Element>) -> R
    ) where Data == IndexedIdentifierCollection<C, ID>, Content == EditableCollectionContent<R, C>,
            C: MutableCollection, C: RandomAccessCollection, R: View, C.Index: Hashable {
        self.init(_data: IndexedIdentifierCollection(base: data.wrappedValue, id: id), id: \.id) { element in
            EditableCollectionContent(content: content(data[element.index]))
        }
        if editActions.rawValue & 1 != 0 {
            _deleteRows = { offsets in
                if let rest = removing(offsets, from: data.wrappedValue) { data.wrappedValue = rest }
            }
        }
        if editActions.rawValue & 2 != 0 {
            _moveRows = { offsets, destination in
                data.wrappedValue.move(fromOffsets: offsets, toOffset: destination)
            }
        }
    }

    public init<C, R>(
        _ data: Binding<C>, editActions: EditActions<C>, @ViewBuilder content: @escaping (Binding<C.Element>) -> R
    ) where Data == IndexedIdentifierCollection<C, ID>, ID == C.Element.ID, Content == EditableCollectionContent<R, C>,
            C: MutableCollection, C: RandomAccessCollection, R: View, C.Element: Identifiable, C.Index: Hashable {
        self.init(data, id: \.id, editActions: editActions, content: content)
    }

    /// Lets a list reorder this collection. Destination offsets use the collection's order before the move
    /// (`SwiftUI.DynamicViewContent.onMove(perform:)`).
    public func onMove(perform action: ((IndexSet, Int) -> Void)?) -> Self {
        var result = self
        result._moveRows = action
        return result
    }

    /// Lets a list delete elements of this collection, by swiping their rows
    /// (`SwiftUI.DynamicViewContent.onDelete(perform:)`).
    public func onDelete(perform action: ((IndexSet) -> Void)?) -> Self {
        var result = self
        result._deleteRows = action
        return result
    }

    #if canImport(CoreTransferable) && canImport(UniformTypeIdentifiers)
    /// Takes what is dropped between the rows of a list (`SwiftUI.DynamicViewContent.onInsert(of:perform:)`).
    public func onInsert(of supportedContentTypes: [UTType], perform action: @escaping (Int, [NSItemProvider]) -> Void) -> Self {
        var result = self
        result._insertRows = (supportedContentTypes.map(\.identifier), { offset, payload in
            let accepted = itemProviders(of: payload).filter { provider in
                supportedContentTypes.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) }
            }
            guard !accepted.isEmpty else { return false }
            action(offset, accepted)
            return true
        })
        return result
    }

    /// Takes the values of `T` dropped between the rows of a list
    /// (`SwiftUI.DynamicViewContent.dropDestination(for:action:)`).
    public func dropDestination<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping ([T], Int) -> Void) -> Self {
        var result = self
        let types = contentTypes(of: T.self)
        result._insertRows = (types.map(\.identifier), { offset, payload in
            let values = payload.items.compactMap { $0 as? T }
            if !values.isEmpty {
                action(values, offset)
                return true
            }
            let accepted = itemProviders(of: payload).filter { provider in
                types.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) }
            }
            guard !accepted.isEmpty else { return false }
            nonisolated(unsafe) let action = action
            load(T.self, from: accepted) { values in
                if !values.isEmpty { action(values, offset) }
            }
            return true
        })
        return result
    }
    #endif
}
