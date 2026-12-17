import AtomicCore

/// Asks the list that holds a row to draw `background` behind it (`.listRowBackground(_:)`). Outside a list it changes
/// nothing.
public struct _ListRowBackgroundModifier: ViewModifier {
    let background: AnyView?

    public func body(content: Content) -> some View { content }
}

/// Asks the list that holds a row to pad it by `insets` instead of the default (`.listRowInsets(_:)`). Outside a list it
/// changes nothing.
public struct _ListRowInsetsModifier: ViewModifier {
    let insets: EdgeInsets?

    public func body(content: Content) -> some View { content }
}

extension View {
    /// Sets the view drawn behind this row of a list, across the whole row.
    public func listRowBackground<V: View>(_ view: V?) -> some View {
        modifier(_ListRowBackgroundModifier(background: view.map { AnyView($0) }))
    }

    /// Sets the space around this row of a list, in place of the list's default; `nil` keeps the default.
    public func listRowInsets(_ insets: EdgeInsets?) -> some View {
        modifier(_ListRowInsetsModifier(insets: insets))
    }
}

/// What the modifiers of a row ask of its list. The innermost one wins, as in SwiftUI.
struct _ListRowDecoration {
    var background: AnyView?
    var insets: EdgeInsets?

    init(of view: Any) {
        for modifier in modifiers(of: view).reversed() {
            if let row = modifier as? _ListRowBackgroundModifier, background == nil { background = row.background }
            if let row = modifier as? _ListRowInsetsModifier, insets == nil { insets = row.insets }
        }
    }

    var isEmpty: Bool { background == nil && insets == nil }
}
