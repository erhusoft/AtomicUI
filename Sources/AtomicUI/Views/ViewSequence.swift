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
    static var _contentType: Any.Type { get }
    static var _modifierType: Any.Type { get }
    var _modifier: Any { get }
    var _content: Any { get }
}

extension ModifiedContent: _ModifiedView {
    fileprivate static var _hasExplicitListTag: Bool {
        Modifier.self is any _TagProviding.Type || Content.self is any _ValueLink.Type
            || (Content.self as? any _ModifiedView.Type)?._hasExplicitListTag == true
    }

    fileprivate static var _contentType: Any.Type { Content.self }
    fileprivate static var _modifierType: Any.Type { Modifier.self }
    fileprivate var _modifier: Any { modifier }
    fileprivate var _content: Any { content }
}

/// The modifier around a view and what it is around, when it has one.
func modifiedParts(of view: Any) -> (modifier: Any, content: Any)? {
    (view as? any _ModifiedView).map { ($0._modifier, $0._content) }
}

/// The types of the modifier around a view and of what it is around, when the type of the view has one.
func modifiedTypes(of type: Any.Type) -> (modifier: Any.Type, content: Any.Type)? {
    (type as? any _ModifiedView.Type).map { ($0._modifierType, $0._contentType) }
}

private protocol _TagProviding {
    var _tagValue: AnyHashable { get }
}

extension _TagTraitWritingModifier: _TagProviding {
    fileprivate var _tagValue: AnyHashable { AnyHashable(tag) }
}

func hasExplicitListTag(_ type: Any.Type) -> Bool {
    type is any _ValueLink.Type || (type as? any _ModifiedView.Type)?._hasExplicitListTag == true
}

/// A link that shows a value, by which its row is chosen in a list.
protocol _ValueLink {}
extension NavigationLink: _ValueLink where Destination == Never {}

/// A link that is a whole row of a list, which the list follows when the row is chosen.
protocol _RowLink {
    var _linkedValue: AnyHashable? { get }
    /// Whether it leads somewhere.
    func _isEnabled(_ navigator: Navigator?) -> Bool
    func _follow(_ navigator: Navigator?)
}

/// Whether a view of this type is a link, or one of the app that has just a link.
func isRowLink(_ type: Any.Type) -> Bool {
    var current = type
    while true {
        if current is any _RowLink.Type { return true }
        if let modified = current as? any _ModifiedView.Type {
            current = modified._contentType
        } else if let view = current as? any View.Type, let body = bodyType(of: view), body != Never.self, body != current {
            current = body
        } else {
            return false
        }
    }
}

func bodyType<V: View>(of _: V.Type) -> Any.Type? { V.Body.self }

/// The link that `view` is, whatever modifiers it has.
func rowLink(of view: Any) -> (any _RowLink)? {
    var current = view
    while let modified = current as? any _ModifiedView { current = modified._content }
    return current as? any _RowLink
}

func listTag(of view: Any) -> AnyHashable? {
    modifiers(of: view).lazy.compactMap { ($0 as? any _TagProviding)?._tagValue }.first ?? rowLink(of: view)?._linkedValue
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
