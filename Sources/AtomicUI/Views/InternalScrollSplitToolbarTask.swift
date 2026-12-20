import Foundation
import AtomicCore

/// Internal scroll root wrapper.
public struct _ScrollViewRoot<Content: View>: View {
    public var content: Content

    public init(content: Content) {
        self.content = content
    }

    public var body: some View {
        content
    }
}
extension _ScrollViewRoot: Sendable where Content: Sendable {}

/// Internal shadow view wrapper.
public struct _ShadowView<Content: View>: View {
    public var content: Content
    public var radius: Double

    public init(content: Content, radius: Double) {
        self.content = content
        self.radius = radius
    }

    public var body: some View {
        content
    }
}
extension _ShadowView: Sendable where Content: Sendable {}

/// Internal size-fitting root view.
public struct _SizeFittingRoot<Content: View>: View {
    public var content: Content

    public init(content: Content) {
        self.content = content
    }

    public var body: some View {
        content
    }
}
extension _SizeFittingRoot: Sendable where Content: Sendable {}

/// Internal split view container view.
public struct _SplitViewContainer<Leading: View, Trailing: View>: View {
    public var leading: Leading
    public var trailing: Trailing

    public init(leading: Leading, trailing: Trailing) {
        self.leading = leading
        self.trailing = trailing
    }

    public var body: some View {
        HStack {
            leading
            trailing
        }
    }
}
extension _SplitViewContainer: Sendable where Leading: Sendable, Trailing: Sendable {}

/// Modifier that removes symbol effects.
public struct _SymbolEffectsRemovedModifier: ViewModifier, Sendable {
    public var isEnabled: Bool

    public init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// Internal symmetrically scaled text view.
public struct _SymmetricallyScaledText: View, Sendable {
    public var text: String
    public var scale: Double

    public init(text: String, scale: Double = 1.0) {
        self.text = text
        self.scale = scale
    }

    public var body: some View {
        Text(text)
    }
}

/// Internal system shape style.
public struct _SystemShapeStyle: ShapeStyle, Sendable {
    public var isDefaultTint: Bool

    public init(isDefaultTint: Bool = true) {
        self.isDefaultTint = isDefaultTint
    }

    public static var tint: _SystemShapeStyle {
        _SystemShapeStyle(isDefaultTint: true)
    }
}

/// Internal tab content body adaptor.
public struct _TabContentBodyAdaptor<Content: View>: View {
    public var content: Content

    public init(content: Content) {
        self.content = content
    }

    public var body: some View {
        content
    }
}
extension _TabContentBodyAdaptor: Sendable where Content: Sendable {}

/// Value container for internal tab view representations.
public struct _TabViewValue: Sendable, Hashable {
    public var index: Int
    public var title: String

    public init(index: Int = 0, title: String = "") {
        self.index = index
        self.title = title
    }
}

/// Internal table column inputs.
public struct _TableColumnInputs: Sendable {
    public var columnIndex: Int

    public init(columnIndex: Int = 0) {
        self.columnIndex = columnIndex
    }
}

/// Internal table column outputs.
public struct _TableColumnOutputs: Sendable {
    public var width: Double?

    public init(width: Double? = nil) {
        self.width = width
    }
}

/// Internal table row inputs.
public struct _TableRowInputs: Sendable {
    public var rowIndex: Int

    public init(rowIndex: Int = 0) {
        self.rowIndex = rowIndex
    }
}

/// Internal table row outputs.
public struct _TableRowOutputs: Sendable {
    public var height: Double?

    public init(height: Double? = nil) {
        self.height = height
    }
}

/// Modifier that runs an async task.
public struct _TaskModifier: ViewModifier, Sendable {
    public var priority: TaskPriority
    public var action: @Sendable () async -> Void

    public init(priority: TaskPriority = .userInitiated, action: @escaping @Sendable () async -> Void) {
        self.priority = priority
        self.action = action
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// Modifier that runs an async task triggered by a value change.
public struct _TaskValueModifier<V: Equatable & Sendable>: ViewModifier, Sendable {
    public var value: V
    public var priority: TaskPriority
    public var action: @Sendable (V) async -> Void

    public init(value: V, priority: TaskPriority = .userInitiated, action: @escaping @Sendable (V) async -> Void) {
        self.value = value
        self.priority = priority
        self.action = action
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// Internal label for text field styles.
public struct _TextFieldStyleLabel: View, Sendable {
    public var title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
    }
}

/// Internal toolbar inputs.
public struct _ToolbarInputs: Sendable {
    public var placement: ToolbarItemPlacement

    public init(placement: ToolbarItemPlacement = .automatic) {
        self.placement = placement
    }
}

/// Internal list container for toolbar items.
public struct _ToolbarItemList: Sendable {
    public var items: [String]

    public init(items: [String] = []) {
        self.items = items
    }
}

/// Internal toolbar outputs.
public struct _ToolbarOutputs: Sendable {
    public var itemCount: Int

    public init(itemCount: Int = 0) {
        self.itemCount = itemCount
    }
}

/// Internal modifier for TouchBar configuration.
public struct _TouchBarModifier: ViewModifier, Sendable {
    public var identifier: String

    public init(identifier: String) {
        self.identifier = identifier
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// Modifier for type-select equivalent behavior on table rows.
public struct _TypeSelectEquivalentTableRowModifier: Sendable {
    public var string: String

    public init(string: String) {
        self.string = string
    }
}

/// Internal content wrapper for WatchKit storyboards.
public struct _WKStoryboardContent: View, Sendable {
    public var storyboardName: String

    public init(storyboardName: String) {
        self.storyboardName = storyboardName
    }

    public var body: some View {
        EmptyView()
    }
}

/// Internal design-time selection identifier.
public struct __DesignTimeSelectionIdentifier: Sendable, Hashable {
    public var id: String

    public init(id: String) {
        self.id = id
    }
}

/// A one-point divider with an eight-point pointer target.
struct _ResizableSplitDivider: View {
    let axis: Axis
    let onStart: () -> Void
    let resize: (Double) -> Void
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        Divider().overlay {
            Color.clear
                .frame(width: axis == .horizontal ? 8 : nil, height: axis == .vertical ? 8 : nil)
                ._onPointerDrag(onStart: onStart, onTranslation: { translation in
                    let offset = axis == .horizontal ? translation.x : translation.y
                    resize(axis == .horizontal && direction == .rightToLeft ? -offset : offset)
                })
                ._pointerCursor(axis == .horizontal ? .resizeLeftRight : .resizeUpDown)
                // The overlay is placed at the divider's origin.
                .offset(x: axis == .horizontal ? -3.5 : 0, y: axis == .vertical ? -3.5 : 0)
        }
    }
}

struct _ResizableSplit<Content: View>: View {
    let axis: Axis
    let content: Content
    @State private var measured: [Int: Double] = [:]
    @State private var minimums: [Int: Double] = [:]
    @State private var overrides: [Int: Double] = [:]
    @State private var drag: Drag?

    private struct Drag {
        let leading: Double
        let total: Double
        let limits: ClosedRange<Double>
    }

    var body: some View {
        Group(subviews: content) { subviews in
            let layout = axis == .horizontal ? AnyLayout(HStackLayout(spacing: 0)) : AnyLayout(VStackLayout(spacing: 0))
            layout {
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 {
                        _ResizableSplitDivider(axis: axis, onStart: {
                            beginDrag(before: index)
                        }) { resize(before: index, by: $0) }
                    }
                    SplitPaneLayout(axis: axis, length: overrides[index]) {
                        subview
                        Color.clear
                            .hidden()
                            .onGeometryChange(for: Double.self) { geometry in
                                axis == .horizontal ? geometry.size.width : geometry.size.height
                            } action: { minimums[index] = $0 }
                    }
                    .onGeometryChange(for: Double.self) { geometry in
                        axis == .horizontal ? geometry.size.width : geometry.size.height
                    } action: { measured[index] = $0 }
                }
            }
            .onChange(of: subviews.count) {
                overrides = [:]
                drag = nil
            }
        }
    }

    private func beginDrag(before index: Int) {
        guard let leading = overrides[index - 1] ?? measured[index - 1],
              let trailing = overrides[index] ?? measured[index] else {
            drag = nil
            return
        }
        let total = leading + trailing
        let minimumLeading = min(leading, max(44, minimums[index - 1] ?? 0))
        let minimumTrailing = min(trailing, max(44, minimums[index] ?? 0))
        drag = Drag(leading: leading, total: total, limits: minimumLeading...max(minimumLeading, total - minimumTrailing))
    }

    private func resize(before index: Int, by offset: Double) {
        guard let drag else { return }
        let width = min(drag.limits.upperBound, max(drag.limits.lowerBound, drag.leading + offset))
        if offset == 0, overrides[index - 1] == nil { return }
        overrides[index - 1] = width
        overrides[index] = drag.total - width
    }
}

/// Sends the panel's minimum length to a geometry observer without drawing a second copy of the panel.
private struct SplitPaneLayout: Layout {
    let axis: Axis
    let length: Double?

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        guard let panel = subviews.first else { return .zero }
        let size = panel.sizeThatFits(length.map { proposed($0, cross: cross(proposal)) } ?? proposal)
        guard let length else { return size }
        return axis == .horizontal ? LayoutSize(width: length, height: size.height)
            : LayoutSize(width: size.width, height: length)
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        guard subviews.count == 2 else { return }
        subviews[0].place(at: LayoutPoint(x: bounds.midX, y: bounds.midY), anchor: .center, proposal: proposal)
        let minimum = subviews[0].sizeThatFits(proposed(0, cross: cross(proposal)))
        let minimumLength = axis == .horizontal ? minimum.width : minimum.height
        subviews[1].place(at: bounds.origin, proposal: proposed(minimumLength, cross: 1))
    }

    private func proposed(_ length: Double, cross: Double?) -> ProposedLayoutSize {
        axis == .horizontal ? ProposedLayoutSize(width: length, height: cross)
            : ProposedLayoutSize(width: cross, height: length)
    }

    private func cross(_ proposal: ProposedLayoutSize) -> Double? {
        axis == .horizontal ? proposal.height : proposal.width
    }
}
