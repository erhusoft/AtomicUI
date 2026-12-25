import Foundation
import struct AtomicGraphics.CGPoint
import struct AtomicGraphics.CGSize
import struct AtomicGraphics.CGRect
import struct AtomicGraphics.CGVector
@_spi(Host) import AtomicCore

/// A scrollable view (`SwiftUI.ScrollView`).
public struct ScrollView<Content: View>: _RemoveGlobalActorIsolation, View {
    public let axes: Axis.Set
    public let showsIndicators: Bool
    public let content: Content

    public init(
        _ axes: Axis.Set = .vertical,
        showsIndicators: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.axes = axes
        self.showsIndicators = showsIndicators
        self.content = content()
    }

    /// How far the content has been scrolled.
    @State private var offset = LayoutPoint(x: 0, y: 0)
    @Environment(\.isScrollEnabled) private var isScrollEnabled
    @Environment(\.scrollTargetBehavior) private var targetBehavior
    @Environment(\.self) private var environment
    @Environment(\.verticalScrollIndicatorVisibility) private var verticalIndicator
    @Environment(\.horizontalScrollIndicatorVisibility) private var horizontalIndicator
    @Environment(\.verticalScrollBounceBehavior) private var verticalBounce
    @Environment(\.horizontalScrollBounceBehavior) private var horizontalBounce

    public var body: some View {
        var indicatorAxes: Axis.Set = []
        if verticalIndicator.isShown { indicatorAxes.insert(.vertical) }
        if horizontalIndicator.isShown { indicatorAxes.insert(.horizontal) }
        var bounceAxes: Axis.Set = []
        if verticalBounce != .basedOnSize { bounceAxes.insert(.vertical) }
        if horizontalBounce != .basedOnSize { bounceAxes.insert(.horizontal) }
        let hasBar = (axes == .vertical ? verticalIndicator : horizontalIndicator) != .never
        let settle: _ScrollTargetResolver? = targetBehavior.map { behavior in
            { proposed, movement, geometry, targets in
                let velocity = AtomicGraphics.CGVector(dx: movement.x, dy: movement.y)
                let size = geometry.graphicsContainerSize
                let initial = ScrollTarget(graphicsRect: .init(origin: geometry.graphicsContentOffset, size: size))
                var target = ScrollTarget(
                    graphicsRect: .init(origin: .init(x: proposed.x, y: proposed.y), size: size),
                    graphicsVelocity: velocity)
                behavior.updateTarget(&target, context: ScrollTargetBehaviorContext(
                    originalTarget: initial, graphicsVelocity: velocity, graphicsContentSize: geometry.graphicsContentSize,
                    graphicsContainerSize: size, axes: axes, environment: environment, layoutTargets: targets))
                let origin = target.graphicsRect.origin
                return LayoutPoint(x: origin.x, y: origin.y)
            }
        }
        return _ScrolledContent(content: content).environment(\._scrollPositionRequest, nil).environment(\._scrollGeometryObservers, [])
            .environment(\._scrollSettings, _ScrollSettings())
            ._scrollable(axes, showsIndicators: showsIndicators, position: $offset, isDisabled: !isScrollEnabled,
                         indicatorAxes: indicatorAxes, hasBar: hasBar, bounceAxes: bounceAxes, settle: settle)
    }
}

extension ScrollIndicatorVisibility {
    /// Whether an indicator with this visibility is drawn. `.hidden` and `.never` both hide it, since this backend draws
    /// no indicators of its own that the system could bring back.
    var isShown: Bool { self != .hidden && self != .never }
}

private struct ScrollEnabledKey: EnvironmentKey {
    static let defaultValue = true
}

private struct VerticalScrollIndicatorKey: EnvironmentKey {
    static let defaultValue = ScrollIndicatorVisibility.automatic
}

private struct HorizontalScrollIndicatorKey: EnvironmentKey {
    static let defaultValue = ScrollIndicatorVisibility.automatic
}

extension EnvironmentValues {
    /// Whether the scroll views within can be scrolled (`SwiftUI.EnvironmentValues.isScrollEnabled`).
    public var isScrollEnabled: Bool {
        get { self[ScrollEnabledKey.self] }
        set { self[ScrollEnabledKey.self] = newValue }
    }

    /// The visibility of the vertical scroll indicators within.
    public var verticalScrollIndicatorVisibility: ScrollIndicatorVisibility {
        get { self[VerticalScrollIndicatorKey.self] }
        set { self[VerticalScrollIndicatorKey.self] = newValue }
    }

    /// The visibility of the horizontal scroll indicators within.
    public var horizontalScrollIndicatorVisibility: ScrollIndicatorVisibility {
        get { self[HorizontalScrollIndicatorKey.self] }
        set { self[HorizontalScrollIndicatorKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Turns scrolling off for the scroll views within. A view that cannot scroll passes scrolling on to the views
    /// around it.
    public func scrollDisabled(_ disabled: Bool) -> some View {
        transformEnvironment(\.isScrollEnabled) { enabled in
            if disabled { enabled = false }
        }
    }

    /// Sets whether the scroll views within draw their indicators along `axes`.
    public func scrollIndicators(_ visibility: ScrollIndicatorVisibility, axes: Axis.Set = [.vertical, .horizontal])
        -> some View {
        transformEnvironment(\.verticalScrollIndicatorVisibility) { value in
            if axes.contains(.vertical) { value = visibility }
        }
        .transformEnvironment(\.horizontalScrollIndicatorVisibility) { value in
            if axes.contains(.horizontal) { value = visibility }
        }
    }
}
