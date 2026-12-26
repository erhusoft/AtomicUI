import Synchronization
@_spi(Host) import AtomicCore

/// Asks the list that holds a row to draw `background` behind it (`.listRowBackground(_:)`). Outside a list it changes
/// nothing.
public struct _ListRowBackgroundModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let background: AnyView?

    public func body(content: Content) -> some View { content }
}

/// Asks the list that holds a row to pad it by `insets` instead of the default (`.listRowInsets(_:)`). Outside a list it
/// changes nothing.
public struct _ListRowInsetsModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let insets: EdgeInsets?

    public func body(content: Content) -> some View { content }
}

nonisolated extension View {
    /// Sets the view drawn behind this row of a list, across the whole row.
    public func listRowBackground<V: View>(_ view: V?) -> some View {
        modifier(_ListRowBackgroundModifier(background: view.map { AnyView($0) }))
    }

    /// Sets the space around this row of a list, in place of the list's default; `nil` keeps the default.
    public func listRowInsets(_ insets: EdgeInsets?) -> some View {
        modifier(_ListRowInsetsModifier(insets: insets))
    }
}

/// Asks the list that holds a row to show `actions` when the row is swiped from `edge` (`.swipeActions`). Outside a list
/// it changes nothing.
public struct _SwipeActionsModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let edge: HorizontalEdge
    let allowsFullSwipe: Bool
    let actions: [AnyView]

    public func body(content: Content) -> some View { content }
}

nonisolated extension View {
    /// Sets the buttons shown when this row of a list is swiped: with two fingers to the left for the `.trailing` edge,
    /// to the right for the `.leading` one.
    public func swipeActions<Actions: View>(
        edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true, @ViewBuilder content: () -> Actions
    ) -> some View {
        modifier(_SwipeActionsModifier(edge: edge, allowsFullSwipe: allowsFullSwipe,
                                       actions: listedViews(of: content()).map { erased($0.view) }))
    }
}

private func erased(_ view: any View) -> AnyView { AnyView(view) }

/// The badge at the end of the row of a list, which has nothing around it when it is of decreased prominence.
struct _RowBadge: _RemoveGlobalActorIsolation, View {
    let badge: Text
    @Environment(\.badgeProminence) private var prominence
    @Environment(\.prominence) private var viewProminence

    var body: some View {
        if prominence == .decreased {
            badge.foregroundStyle(HierarchicalShapeStyle.secondary)
        } else if prominence == .increased || viewProminence == .increased {
            badge.font(.system(size: 11, weight: .semibold))
                .foregroundStyle(Color.white)
                .padding(.horizontal, 6)
                .frame(minWidth: 20, minHeight: 18)
                .background(Capsule().fill(Color.accentColor))
        } else {
            badge.font(.system(size: 11, weight: .medium))
                .foregroundStyle(HierarchicalShapeStyle.secondary)
                .padding(.horizontal, 6)
                .frame(minWidth: 20, minHeight: 18)
                .background(Capsule().fill(Color.primary.opacity(0.06)))
        }
    }
}

/// Asks the list that holds a row to show `label` at the row's trailing end (`.badge`). Outside a list it changes
/// nothing.
public struct _BadgeModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let label: Text?
    var count: Int?

    public func body(content: Content) -> some View {
        content._menuItemTexts().environment(\._menuBadge, count.map { .count($0) } ?? label.map { .text($0.plainString) })
            ._accessibility { $0.value = label?.plainString }
    }
}

nonisolated extension View {
    /// Shows `count` at the trailing end of this row of a list; zero shows nothing (`SwiftUI.View.badge(_:)`).
    public func badge(_ count: Int) -> some View {
        modifier(_BadgeModifier(label: count == 0 ? nil : Text("\(count)"), count: count == 0 ? nil : count))
    }

    /// Shows `label` at the trailing end of this row of a list; `nil` shows nothing.
    public func badge(_ label: Text?) -> some View {
        modifier(_BadgeModifier(label: label))
    }

    /// Shows `label` at the trailing end of this row of a list; `nil` shows nothing.
    public func badge<S: StringProtocol>(_ label: S?) -> some View {
        modifier(_BadgeModifier(label: label.map { Text(String($0)) }))
    }
}

/// What the modifiers of a row ask of its list. The innermost one wins, as in SwiftUI.
struct _ListRowDecoration {
    var background: AnyView?
    var insets: EdgeInsets?
    var leadingActions: [AnyView]?
    var trailingActions: [AnyView]?
    var badge: Text?
    var separator: (top: Visibility, bottom: Visibility) = (.automatic, .automatic)
    var separatorTint: (top: Color?, bottom: Color?) = (nil, nil)
    var tint: Color?
    var isMoveDisabled = false
    var isDeleteDisabled = false
    var isSelectionDisabled = false
    private var hasTraits = false

    init(of view: Any) {
        for modifier in modifiers(of: view).reversed() {
            if let row = modifier as? _ListRowBackgroundModifier, background == nil { background = row.background }
            if let row = modifier as? _ListRowInsetsModifier, insets == nil { insets = row.insets }
            if let row = modifier as? _BadgeModifier, badge == nil { badge = row.label }
            if let row = modifier as? _ListRowTraitModifier {
                hasTraits = true
                switch row.trait {
                case let .separator(visibility, edges):
                    if edges.contains(.top), separator.top == .automatic { separator.top = visibility }
                    if edges.contains(.bottom), separator.bottom == .automatic { separator.bottom = visibility }
                case let .separatorTint(color, edges):
                    if edges.contains(.top) { separatorTint.top = separatorTint.top ?? color }
                    if edges.contains(.bottom) { separatorTint.bottom = separatorTint.bottom ?? color }
                case let .itemTint(color): tint = tint ?? color
                case let .deleteDisabled(disabled): isDeleteDisabled = isDeleteDisabled || disabled
                case let .moveDisabled(disabled): isMoveDisabled = isMoveDisabled || disabled
                case let .selectionDisabled(disabled): isSelectionDisabled = isSelectionDisabled || disabled
                }
            }
            if let row = modifier as? _SwipeActionsModifier {
                if row.edge == .leading, leadingActions == nil { leadingActions = row.actions }
                if row.edge == .trailing, trailingActions == nil { trailingActions = row.actions }
            }
        }
    }

    var isEmpty: Bool { background == nil && insets == nil && !hasSwipeActions && badge == nil && !hasTraits }

    var hasSwipeActions: Bool { leadingActions != nil || trailingActions != nil }
}

/// A row of a list that moves aside, as it is swiped, to show the buttons behind it.
struct _SwipeRow<Content: View>: _RemoveGlobalActorIsolation, View {
    static var actionWidth: Double { 72 }

    let content: Content
    let leading: [AnyView]
    let trailing: [AnyView]
    /// How far the row has moved: to the right while it shows the leading actions, to the left for the trailing ones.
    @State private var offset = 0.0

    var body: some View {
        let leadingWidth = Double(leading.count) * Self.actionWidth
        let trailingWidth = Double(trailing.count) * Self.actionWidth
        let shown = min(max(offset, -trailingWidth), leadingWidth)
        let binding = $offset
        // The buttons go over the row, in the room it leaves as it moves aside, so that they take the clicks there.
        return ZStack {
            content.offset(x: shown)
            if shown > 0 {
                HStack(spacing: 0) {
                    actions(leading)
                    Spacer(minLength: 0)
                }
            }
            if shown < 0 {
                HStack(spacing: 0) {
                    Spacer(minLength: 0)
                    actions(trailing)
                }
            }
        }
        ._onScrollWheel { deltaX, deltaY in
            // Up and down belong to the list.
            guard abs(deltaX) > abs(deltaY) else { return false }
            binding.wrappedValue = min(max(binding.wrappedValue + deltaX, -trailingWidth), leadingWidth)
            return true
        }
    }

    private func actions(_ views: [AnyView]) -> some View {
        ForEach(Array(views.enumerated()), id: \.offset) { _, action in
            action
                .buttonStyle(.borderless)
                .frame(width: Self.actionWidth)
                .frame(maxHeight: .infinity)
        }
    }
}

/// A modifier with which the row of a list that it is on is dragged whole.
protocol _RowDragging {
    var _dragged: [Any] { get }
}

extension EnvironmentValues {
    /// How many of the modifiers that come next inside drag the whole row of the list they are in.
    @Entry var _rowDragParts = 0
}

private protocol _Branches { static var _branches: [Any.Type] { get } }
extension _ConditionalContent: _Branches { fileprivate static var _branches: [Any.Type] { [TrueContent.self, FalseContent.self] } }
extension Optional: _Branches { fileprivate static var _branches: [Any.Type] { [Wrapped.self] } }

/// How many modifiers of a view of this type, and not of the views it holds, drag the row that it is.
func rowDragParts(of type: Any.Type) -> Int {
    let id = ObjectIdentifier(type)
    if let known = knownDragParts.withLock({ $0[id] }) { return known }
    func count(_ type: Any.Type, depth: Int) -> Int {
        guard depth < 64 else { return 0 }
        if let branches = type as? any _Branches.Type { return branches._branches.map { count($0, depth: depth + 1) }.max() ?? 0 }
        if let parts = modifiedTypes(of: type) {
            return (parts.modifier is any _RowDragging.Type ? 1 : 0) + count(parts.content, depth: depth + 1)
        }
        if let view = type as? any View.Type, let body = bodyType(of: view), body != Never.self { return count(body, depth: depth + 1) }
        return 0
    }
    let found = count(type, depth: 0)
    knownDragParts.withLock { $0[id] = found }
    return found
}

private let knownDragParts = Mutex<[ObjectIdentifier: Int]>([:])

/// What the modifiers of a row give to be dragged, for one that is not on the screen.
func dragged(with view: Any) -> [Any] {
    modifiers(of: view).flatMap { ($0 as? any _RowDragging)?._dragged ?? [] }
}
