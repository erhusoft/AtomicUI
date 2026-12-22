@_spi(Host) import AtomicCore

/// An element of a tree and what is inside it, already without the types of the tree.
struct _OutlineNode {
    let id: AnyHashable
    let view: () -> any View
    /// `nil` when the element cannot hold others.
    let children: (() -> [_OutlineNode])?
}

/// The contents of an element of an `OutlineGroup` (`SwiftUI.OutlineSubgroupChildren`).
public struct OutlineSubgroupChildren: View {
    let nodes: [_OutlineNode]

    public var body: some View { _OutlineRows(nodes: nodes) }
}

/// One row for each element, with a disclosure group for those that hold others.
private struct _OutlineRows: View {
    let nodes: [_OutlineNode]

    var body: AnyView {
        AnyView(VStack(spacing: 8) {
            ForEach(nodes, id: \.id) { node in
                if let children = node.children {
                    DisclosureGroup {
                        OutlineSubgroupChildren(nodes: children())
                    } label: {
                        AnyView(node.view())
                    }
                } else {
                    AnyView(node.view())
                }
            }
        })
    }
}

/// Makes the views of a tree of data, each element with the ones inside it (`SwiftUI.OutlineGroup`). A list shows them
/// as rows of its own.
public struct OutlineGroup<Data: RandomAccessCollection, ID: Hashable, Parent, Leaf, Subgroup> {
    let nodes: [_OutlineNode]
}

extension OutlineGroup: View where Parent: View, Leaf: View, Subgroup: View {
    public var body: some View { _OutlineRows(nodes: nodes) }
}

private func outline<Data: RandomAccessCollection, ID: Hashable, Leaf: View>(
    _ data: Data, id: KeyPath<Data.Element, ID>, children: KeyPath<Data.Element, Data?>,
    content: @escaping (Data.Element) -> Leaf
) -> [_OutlineNode] {
    data.map { element in
        _OutlineNode(id: AnyHashable(element[keyPath: id]), view: { content(element) },
                     children: element[keyPath: children].map { inside in
                         { outline(inside, id: id, children: children, content: content) }
                     })
    }
}

private func outline<C: MutableCollection & RandomAccessCollection, ID: Hashable, Leaf: View>(
    _ data: Binding<C>, id: KeyPath<C.Element, ID>, children: WritableKeyPath<C.Element, C?>,
    content: @escaping (Binding<C.Element>) -> Leaf
) -> [_OutlineNode] {
    data.map { element in outline(element, id: id, children: children, content: content) }
}

private func outline<C: MutableCollection & RandomAccessCollection, ID: Hashable, Leaf: View>(
    _ element: Binding<C.Element>, id: KeyPath<C.Element, ID>, children: WritableKeyPath<C.Element, C?>,
    content: @escaping (Binding<C.Element>) -> Leaf
) -> _OutlineNode {
    let value = element.wrappedValue
    return _OutlineNode(id: AnyHashable(value[keyPath: id]), view: { content(element) },
                        children: value[keyPath: children].map { inside in
                            {
                                let binding = Binding<C>(
                                    get: { element.wrappedValue[keyPath: children] ?? inside },
                                    set: { element.wrappedValue[keyPath: children] = $0 })
                                return outline(binding, id: id, children: children, content: content)
                            }
                        })
}

extension OutlineGroup where Parent: View, Parent == Leaf, Subgroup == DisclosureGroup<Parent, OutlineSubgroupChildren> {
    public init<DataElement>(
        _ root: DataElement, id: KeyPath<DataElement, ID>, children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where DataElement == Data.Element {
        nodes = [_OutlineNode(id: AnyHashable(root[keyPath: id]), view: { content(root) },
                              children: root[keyPath: children].map { inside in
                                  { outline(inside, id: id, children: children, content: content) }
                              })]
    }

    public init<DataElement>(
        _ data: Data, id: KeyPath<DataElement, ID>, children: KeyPath<DataElement, Data?>,
        @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where DataElement == Data.Element {
        nodes = outline(data, id: id, children: children, content: content)
    }

    public init<C, E>(
        _ root: Binding<E>, id: KeyPath<E, ID>, children: WritableKeyPath<E, C?>,
        @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    ) where Data == Binding<C>, C: MutableCollection, C: RandomAccessCollection, E == C.Element {
        nodes = [outline(root, id: id, children: children, content: content)]
    }

    public init<C, E>(
        _ data: Binding<C>, id: KeyPath<E, ID>, children: WritableKeyPath<E, C?>,
        @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    ) where Data == Binding<C>, C: MutableCollection, C: RandomAccessCollection, E == C.Element {
        nodes = outline(data, id: id, children: children, content: content)
    }
}

extension OutlineGroup where ID == Data.Element.ID, Parent: View, Parent == Leaf,
                             Subgroup == DisclosureGroup<Parent, OutlineSubgroupChildren>, Data.Element: Identifiable {
    public init<DataElement>(
        _ root: DataElement, children: KeyPath<DataElement, Data?>, @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement: Identifiable, DataElement == Data.Element {
        self.init(root, id: \.id, children: children, content: content)
    }

    public init<DataElement>(
        _ data: Data, children: KeyPath<DataElement, Data?>, @ViewBuilder content: @escaping (DataElement) -> Leaf
    ) where ID == DataElement.ID, DataElement: Identifiable, DataElement == Data.Element {
        self.init(data, id: \.id, children: children, content: content)
    }

    public init<C, E>(
        _ root: Binding<E>, children: WritableKeyPath<E, C?>, @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    ) where Data == Binding<C>, ID == E.ID, C: MutableCollection, C: RandomAccessCollection, E: Identifiable, E == C.Element {
        self.init(root, id: \.id, children: children, content: content)
    }

    public init<C, E>(
        _ data: Binding<C>, children: WritableKeyPath<E, C?>, @ViewBuilder content: @escaping (Binding<E>) -> Leaf
    ) where Data == Binding<C>, ID == E.ID, C: MutableCollection, C: RandomAccessCollection, E: Identifiable, E == C.Element {
        self.init(data, id: \.id, children: children, content: content)
    }
}
