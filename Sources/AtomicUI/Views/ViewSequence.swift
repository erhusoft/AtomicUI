import AtomicCore

/// Content that stands for several views, one after another.
protocol _ViewSequence {
    func _sequence() -> [(view: Any, id: AnyHashable?)]
}

extension TupleView: _ViewSequence {
    func _sequence() -> [(view: Any, id: AnyHashable?)] {
        Mirror(reflecting: value).children.map { ($0.value, nil) }
    }
}

extension ForEach: _ViewSequence {
    func _sequence() -> [(view: Any, id: AnyHashable?)] {
        data.map { element in (content(element), idGenerator.map { AnyHashable(element[keyPath: $0]) }) }
    }
}

private protocol _ModifiedView {
    static var _hasExplicitListTag: Bool { get }
    var _modifier: Any { get }
    var _content: Any { get }
}

extension ModifiedContent: _ModifiedView {
    fileprivate static var _hasExplicitListTag: Bool {
        Modifier.self is any _TagProviding.Type || (Content.self as? any _ModifiedView.Type)?._hasExplicitListTag == true
    }

    fileprivate var _modifier: Any { modifier }
    fileprivate var _content: Any { content }
}

private protocol _TagProviding {
    var _tagValue: AnyHashable { get }
}

extension _TagTraitWritingModifier: _TagProviding {
    fileprivate var _tagValue: AnyHashable { AnyHashable(tag) }
}

func hasExplicitListTag(_ type: Any.Type) -> Bool {
    (type as? any _ModifiedView.Type)?._hasExplicitListTag == true
}

func listTag(of view: Any) -> AnyHashable? {
    modifiers(of: view).lazy.compactMap { ($0 as? any _TagProviding)?._tagValue }.first
}

/// The modifiers around `view`, from the outside in.
func modifiers(of view: Any) -> [Any] {
    var found: [Any] = []
    var current = view
    while let modified = current as? any _ModifiedView {
        found.append(modified._modifier)
        current = modified._content
    }
    return found
}

/// The views written in `content`, one by one, each with its `tag` or else the identifier its `ForEach` gave it. The
/// content of the `body` of another view is not seen.
func listedViews(of content: Any) -> [(view: any View, tag: AnyHashable?)] {
    var views: [(view: any View, tag: AnyHashable?)] = []
    // Walked without recursion, keeping the order.
    var pending: [(value: Any, tag: AnyHashable?)] = [(content, nil)]
    while let (value, tag) = pending.popLast() {
        if let many = value as? any _ViewSequence {
            pending.append(contentsOf: many._sequence().reversed().map { ($0.view, $0.id ?? tag) })
            continue
        }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            if let wrapped = mirror.children.first?.value {
                pending.append((wrapped, tag))
            }
            continue
        }
        guard let view = value as? any View, !(value is EmptyView) else { continue }
        let own = listTag(of: view)
        views.append((view, own ?? tag))
    }
    return views
}
