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

extension ForEach: _ViewSequence where Content: View {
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

/// The views written in `content`, one by one, each with its `tag` or else the identifier its `ForEach` gave it. A view of
/// the app whose body gives several is opened, unless it has modifiers of its own.
func listedViews(of content: Any) -> [(view: any View, tag: AnyHashable?)] {
    var views: [(view: any View, tag: AnyHashable?)] = []
    // Walked without recursion, keeping the order.
    var pending: [(value: Any, tag: AnyHashable?, path: [AnyHashable])] = [(content, nil, [])]
    while let (value, tag, path) = pending.popLast() {
        if let many = value as? any _ViewSequence {
            pending.append(contentsOf: many._sequence().enumerated().reversed().map { index, element in
                (element.view, element.id ?? tag, path + [element.id ?? AnyHashable(index)])
            })
            continue
        }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            if let wrapped = mirror.children.first?.value {
                pending.append((wrapped, tag, path))
            }
            continue
        }
        guard let view = value as? any View, !(value is EmptyView) else { continue }
        if let body = _openedBody(of: view, at: path) {
            pending.append((body, tag, path + ["body"]))
            continue
        }
        let own = listTag(of: view)
        views.append((view, own ?? tag))
    }
    return views
}
