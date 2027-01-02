import Foundation
import AtomicCore

/// Internal scroll root wrapper.
public struct _ScrollViewRoot<Content: View>: _RemoveGlobalActorIsolation, View {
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
public struct _ShadowView<Content: View>: _RemoveGlobalActorIsolation, View {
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
public struct _SizeFittingRoot<Content: View>: _RemoveGlobalActorIsolation, View {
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
public struct _SplitViewContainer<Leading: View, Trailing: View>: _RemoveGlobalActorIsolation, View {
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
public struct _SymbolEffectsRemovedModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var isEnabled: Bool

    public init(isEnabled: Bool = true) {
        self.isEnabled = isEnabled
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// Internal symmetrically scaled text view.
public struct _SymmetricallyScaledText: _RemoveGlobalActorIsolation, View, Sendable {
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
public struct _TabContentBodyAdaptor<Content: View>: _RemoveGlobalActorIsolation, View {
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
    public var width: CGFloat?

    public init(width: CGFloat? = nil) {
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
    public var height: CGFloat?

    public init(height: CGFloat? = nil) {
        self.height = height
    }
}

/// Modifier that runs an async task.
public struct _TaskModifier: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce, Sendable {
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
public struct _TaskValueModifier<V: Equatable & Sendable>: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce, Sendable {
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
public struct _TextFieldStyleLabel: _RemoveGlobalActorIsolation, View, Sendable {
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
public struct _TouchBarModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var identifier: String

    public init(identifier: String) {
        self.identifier = identifier
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// Internal content wrapper for WatchKit storyboards.
public struct _WKStoryboardContent: _RemoveGlobalActorIsolation, View, Sendable {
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

/// The line between two panels, as the thin divider of AppKit: a light one lets the background through, a dark one is black.
private struct _SplitLine: _RemoveGlobalActorIsolation, View {
    let axis: Axis
    let isSidebarEdge: Bool
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        line.frame(width: axis == .horizontal ? 1 : nil, height: axis == .vertical ? 1 : nil)
            .overlay(alignment: .leading) {
                // The detail is over the sidebar and leaves a little shadow on it.
                if isSidebarEdge, colorScheme != .dark {
                    HStack(spacing: 0) {
                        Color.black.opacity(0.0045).frame(width: 1)
                        Color.black.opacity(0.0122).frame(width: 1)
                    }
                    .offset(x: -2)
                    .allowsHitTesting(false)
                }
            }
    }

    private var line: Color {
        if colorScheme == .dark { return .black }
        return isSidebarEdge ? Color(red: 228.0 / 255, green: 228.0 / 255, blue: 228.0 / 255) : Color.black.opacity(0.1)
    }
}

/// A one-point divider with an eight-point pointer target.
struct _ResizableSplitDivider: _RemoveGlobalActorIsolation, View {
    let axis: Axis
    /// Whether the panel before it is the sidebar of a split view.
    var isSidebarEdge = false
    let onStart: () -> Void
    var onEnd: () -> Void = {}
    /// Whether the line is drawn: a divider that is still held after its panel closed has only the part to drag.
    var showsLine = true
    let resize: (Double) -> Void
    @Environment(\.layoutDirection) private var direction

    var body: some View {
        _SplitLine(axis: axis, isSidebarEdge: isSidebarEdge).opacity(showsLine ? 1 : 0).overlay {
            Color.clear
                .frame(width: axis == .horizontal ? 8 : nil, height: axis == .vertical ? 8 : nil)
                ._onPointerDrag(onStart: onStart, onTranslation: { translation in
                    let offset = axis == .horizontal ? translation.x : translation.y
                    resize(axis == .horizontal && direction == .rightToLeft ? -offset : offset)
                }, onEnd: onEnd)
                ._pointerCursor(axis == .horizontal ? .resizeLeftRight : .resizeUpDown)
                // A divider is dragged with the click that brings its window to the front, as in an `NSSplitView`.
                .allowsWindowActivationEvents(true)
        }
    }
}

struct _ResizableSplit<Content: View>: _RemoveGlobalActorIsolation, View {
    let axis: Axis
    let content: Content
    @State private var overrides: [Int: CGFloat] = [:]
    @State private var drag: Drag?
    @State private var panels = SplitPanels()

    private struct Drag {
        let leading: Double
        let total: Double
        let limits: ClosedRange<Double>
    }

    var body: some View {
        Group(subviews: content) { subviews in
            SplitLayout(axis: axis, lengths: overrides, panels: panels) {
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 {
                        _ResizableSplitDivider(axis: axis, onStart: {
                            beginDrag(before: index)
                        }) { resize(before: index, by: $0) }
                    }
                    subview
                }
            }
            .onChange(of: subviews.count) {
                overrides = [:]
                drag = nil
            }
        }
    }

    private func beginDrag(before index: Int) {
        guard panels.lengths.indices.contains(index), panels.least.indices.contains(index) else {
            drag = nil
            return
        }
        // What the others have stays as it is while these two are dragged.
        overrides = Dictionary(uniqueKeysWithValues: panels.lengths.enumerated().map { ($0, CGFloat($1)) })
        let leading = panels.lengths[index - 1], trailing = panels.lengths[index], total = leading + trailing
        let minimumLeading = min(leading, max(44, panels.least[index - 1]))
        let minimumTrailing = min(trailing, max(44, panels.least[index]))
        drag = Drag(leading: leading, total: total, limits: minimumLeading...max(minimumLeading, total - minimumTrailing))
    }

    private func resize(before index: Int, by offset: Double) {
        guard let drag else { return }
        let width = min(drag.limits.upperBound, max(drag.limits.lowerBound, drag.leading + offset))
        overrides[index - 1] = width
        overrides[index] = drag.total - width
    }
}

/// Shares the room out among the panels as the split view of AppKit does, with a divider between each two.
private struct SplitLayout: Layout {
    let axis: Axis
    /// The lengths given by dragging the dividers, by panel.
    let lengths: [Int: CGFloat]
    /// Told how long the panels are.
    let panels: SplitPanels

    /// How long a panel is before the room is shared out, unless it has to be longer.
    private static let start = 100.0

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        proposal.replacingUnspecifiedDimensions(by: .zero)
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        let isRow = axis == .horizontal
        func measure(_ view: LayoutSubview, _ length: Double, _ across: Double) -> (length: Double, across: Double) {
            let size = view.sizeThatFits(isRow ? ProposedLayoutSize(width: length, height: across) : ProposedLayoutSize(width: across, height: length))
            return isRow ? (size.width, size.height) : (size.height, size.width)
        }
        let across: Double = isRow ? bounds.height : bounds.width
        let panels = stride(from: 0, to: subviews.count, by: 2).map { subviews[$0] }
        let dividers = stride(from: 1, to: subviews.count, by: 2).map { subviews[$0] }
        let thickness = dividers.map { measure($0, 1, across).length }
        let room = (isRow ? bounds.width : bounds.height) - thickness.reduce(0, +)
        let least = panels.map { measure($0, 0, across).length }, most = panels.map { measure($0, .infinity, across).length }
        let first = panels.indices.map { lengths[$0].map { Double($0) } ?? max(least[$0], Self.start) }
        let highest = panels.map(\.priority).max() ?? 0
        let isFirst = panels.map { $0.priority == highest }
        // The panels of a lower priority keep the length they start with, while the others have their least one.
        let kept = panels.indices.map { isFirst[$0] ? least[$0] : max(least[$0], min(first[$0], most[$0])) }
        let isEnough = kept.reduce(0, +) <= room
        var found = panels.indices.map { isFirst[$0] == isEnough ? nil : kept[$0] }
        while true {
            let open = panels.indices.filter { found[$0] == nil }
            guard !open.isEmpty else { break }
            let left = room - found.reduce(0) { $0 + ($1 ?? 0) }, total = open.reduce(0) { $0 + first[$1] }
            let share = Dictionary(uniqueKeysWithValues: open.map { ($0, total > 0 ? left * first[$0] / total : 0) })
            // A panel that cannot be that long takes what it can, and the others share the rest.
            let short = open.filter { share[$0]! < least[$0] }, long = open.filter { share[$0]! > most[$0] }
            let missing = short.reduce(0) { $0 + least[$1] - share[$1]! } - long.reduce(0) { $0 + share[$1]! - most[$1] }
            for index in missing >= 0 ? short : [] { found[index] = least[index] }
            for index in missing <= 0 ? long : [] { found[index] = most[index] }
            if short.isEmpty, long.isEmpty { for index in open { found[index] = share[index]! } }
        }
        self.panels.least = least
        self.panels.lengths = []
        // Everything starts on a whole point.
        var position = 0.0
        for index in panels.indices {
            let start = (position + 0.5).rounded(.down)
            position += found[index] ?? 0
            let length = max(0, (position + 0.5).rounded(.down) - start)
            self.panels.lengths.append(length)
            place(panels[index], in: bounds, from: start, length: length, across: across)
            if index < dividers.count {
                place(dividers[index], in: bounds, from: start + length, length: thickness[index], across: across)
                position += thickness[index]
            }
        }
    }

    /// A panel smaller than its room is in the middle of it.
    private func place(_ view: LayoutSubview, in bounds: LayoutRect, from start: Double, length: Double, across: Double) {
        let middle = start + length / 2
        if axis == .horizontal {
            view.place(at: LayoutPoint(x: bounds.minX + middle, y: bounds.midY), anchor: .center,
                       proposal: ProposedLayoutSize(width: length, height: across))
        } else {
            view.place(at: LayoutPoint(x: bounds.midX, y: bounds.minY + middle), anchor: .center,
                       proposal: ProposedLayoutSize(width: across, height: length))
        }
    }
}

/// How long the panels of a split view are and the least they can be, found when they are placed and read when a divider
/// starts to be dragged.
private final class SplitPanels: @unchecked Sendable {
    var lengths: [Double] = []
    var least: [Double] = []
}
