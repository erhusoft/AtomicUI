import Foundation
import struct AtomicGraphics.CGAffineTransform
import AtomicCore

// MARK: - _GridUnsizedAxesModifier, _HoverRegionModifier, _HoverTableRowModifier
/// A view modifier specifying unsized axes in a grid (`SwiftUI._GridUnsizedAxesModifier`).
public struct _GridUnsizedAxesModifier: ViewModifier, Sendable {
    public var axes: Axis.Set

    public init(axes: Axis.Set) {
        self.axes = axes
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier that manages hover regions (`SwiftUI._HoverRegionModifier`).
public struct _HoverRegionModifier: ViewModifier, Sendable {
    public var isEnabled: Bool

    public init(isEnabled: Bool) {
        self.isEnabled = isEnabled
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A modifier applied to hoverable table rows (`SwiftUI._HoverTableRowModifier`).
public struct _HoverTableRowModifier: _TableRowContentModifier, Sendable {
    public typealias Content = TableRow<AnyIdentifiable>
    public typealias Body = TableRow<AnyIdentifiable>

    public init() {}

    public func body(content: TableRow<AnyIdentifiable>) -> TableRow<AnyIdentifiable> {
        content
    }
}

// MARK: - _IdentifiedModifier, _IdentifiedViewsKey, _IndefiniteSymbolEffectModifier
/// A view modifier tagging content with an identifier (`SwiftUI._IdentifiedModifier`).
public struct _IdentifiedModifier: ViewModifier, @unchecked Sendable {
    public var identifier: AnyHashable

    public init(identifier: AnyHashable) {
        self.identifier = identifier
    }

    public func body(content: Content) -> some View {
        let id = identifier
        return content
            .id(id)
            .transformEnvironment(\._identifiedViews) { $0.append(id) }
    }
}

/// Environment key tracking identified views in the hierarchy (`SwiftUI._IdentifiedViewsKey`).
public struct _IdentifiedViewsKey: EnvironmentKey {
    public static var defaultValue: [AnyHashable] { [] }
}

extension EnvironmentValues {
    public var _identifiedViews: [AnyHashable] {
        get { self[_IdentifiedViewsKey.self] }
        set { self[_IdentifiedViewsKey.self] = newValue }
    }
}

/// A view modifier applying an indefinite symbol effect (`SwiftUI._IndefiniteSymbolEffectModifier`).
public struct _IndefiniteSymbolEffectModifier: ViewModifier, Sendable {
    public var isActive: Bool

    public init(isActive: Bool) {
        self.isActive = isActive
    }

    public func body(content: Content) -> some View {
        content
    }
}

// MARK: - _IsLinkedGroupTraitKey, _LayoutDirectionBehaviorEffect, _ListValue, _MenuBarExtraValue
/// Trait key indicating whether a group is linked (`SwiftUI._IsLinkedGroupTraitKey`).
public struct _IsLinkedGroupTraitKey: _ViewTraitKey {
    public static let defaultValue: Bool = false
}

/// An effect controlling layout direction behavior (`SwiftUI._LayoutDirectionBehaviorEffect`).
public struct _LayoutDirectionBehaviorEffect: Sendable, Hashable {
    public var behavior: Int

    public init(behavior: Int) {
        self.behavior = behavior
    }
}

/// Internal value wrapper for lists (`SwiftUI._ListValue`).
public struct _ListValue: Sendable, Hashable {
    public init() {}
}

/// Internal value wrapper for menu bar extras (`SwiftUI._MenuBarExtraValue`).
public struct _MenuBarExtraValue: Sendable, Hashable {
    public init() {}
}

// MARK: - _ModifiersGesture, _NavigationDestinationCollection, _OverlayLayout
/// A gesture combined with key modifiers (`SwiftUI._ModifiersGesture`).
public struct _ModifiersGesture<G: Gesture>: Gesture {
    public typealias Value = G.Value

    public var gesture: G
    public var modifiers: EventModifiers

    public init(gesture: G, modifiers: EventModifiers) {
        self.gesture = gesture
        self.modifiers = modifiers
    }

    public var body: Never {
        fatalError("_ModifiersGesture cannot evaluate body directly")
    }
}

/// A collection tracking navigation destinations (`SwiftUI._NavigationDestinationCollection`).
public struct _NavigationDestinationCollection: Sendable {
    public init() {}
}

/// A container layout for overlay presentation (`SwiftUI._OverlayLayout`).
public struct _OverlayLayout: Layout, Sendable {
    public var alignment: Alignment

    public init(alignment: Alignment = .center) {
        self.alignment = alignment
    }

    public func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout ()) -> LayoutSize {
        let w = proposal.width ?? 0
        let h = proposal.height ?? 0
        return LayoutSize(width: w, height: h)
    }

    public func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: proposal)
        }
    }
}

// MARK: - _PagingView, _PagingViewConfig, _PickerValue, _ProjectionEffect, _PullDownButton
/// Configuration options for a paging view (`SwiftUI._PagingViewConfig`).
public struct _PagingViewConfig: Sendable, Hashable {
    public var pageIndex: Int

    public init(pageIndex: Int = 0) {
        self.pageIndex = pageIndex
    }
}

/// A view arranging content in pages (`SwiftUI._PagingView`).
public struct _PagingView<Content: View>: View {
    public var config: _PagingViewConfig
    public var content: Content

    public init(config: _PagingViewConfig, @ViewBuilder content: () -> Content) {
        self.config = config
        self.content = content()
    }

    public var body: some View {
        HStack {
            content
        }
    }
}

/// Internal value wrapper for pickers (`SwiftUI._PickerValue`).
public struct _PickerValue: Sendable, Hashable {
    public init() {}
}

/// A projection effect transforming views with a 2D affine transform (`SwiftUI._ProjectionEffect`).
public struct _ProjectionEffect: GeometryEffect, Sendable {
    private var graphicsTransform: AtomicGraphics.CGAffineTransform

    public var transform: AtomicGraphics.CGAffineTransform.PlatformValue {
        get { graphicsTransform.platformValue }
        set { graphicsTransform = .init(platformValue: newValue) }
    }

    public init(transform: AtomicGraphics.CGAffineTransform.PlatformValue) {
        graphicsTransform = .init(platformValue: transform)
    }

    public func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(affine: graphicsTransform)
    }
}

/// A pull-down menu button (`SwiftUI._PullDownButton`).
public struct _PullDownButton<Label: View, Content: View>: View {
    public var label: Label
    public var content: Content

    public init(label: Label, @ViewBuilder content: () -> Content) {
        self.label = label
        self.content = content()
    }

    public var body: some View {
        Menu(content: { content }, label: { label })
    }
}

// MARK: - _SceneInputs, _SceneOutputs, _ScrollView, _ScrollViewBoundsModifiers, _ScrollViewConfig, _ScrollViewProxy
/// Inputs provided to scenes during lifecycle resolution (`SwiftUI._SceneInputs`).
public struct _SceneInputs: Sendable {
    public init() {}
}

/// Outputs returned from scenes during lifecycle resolution (`SwiftUI._SceneOutputs`).
public struct _SceneOutputs: Sendable {
    public init() {}
}

/// Configuration settings for an internal scroll view (`SwiftUI._ScrollViewConfig`).
public struct _ScrollViewConfig: Sendable, Hashable {
    public var showsIndicators: Bool

    public init(showsIndicators: Bool = true) {
        self.showsIndicators = showsIndicators
    }
}

/// An internal implementation of a scroll view (`SwiftUI._ScrollView`).
public struct _ScrollView<Content: View>: View {
    public var config: _ScrollViewConfig
    public var content: Content

    public init(config: _ScrollViewConfig = _ScrollViewConfig(), @ViewBuilder content: () -> Content) {
        self.config = config
        self.content = content()
    }

    public var body: some View {
        ScrollView {
            content
        }
    }
}

/// A modifier tracking scroll view bounds (`SwiftUI._ScrollViewBoundsModifier`).
public struct _ScrollViewBoundsModifier: ViewModifier, Sendable {
    public var coordinateSpace: String

    public init(coordinateSpace: String) {
        self.coordinateSpace = coordinateSpace
    }

    public func body(content: Content) -> some View {
        content.coordinateSpace(name: coordinateSpace)
    }
}

/// A secondary modifier tracking scroll view bounds (`SwiftUI._ScrollViewBoundsModifier2`).
public struct _ScrollViewBoundsModifier2: ViewModifier, Sendable {
    public var coordinateSpace: String

    public init(coordinateSpace: String) {
        self.coordinateSpace = coordinateSpace
    }

    public func body(content: Content) -> some View {
        content.coordinateSpace(name: coordinateSpace)
    }
}

/// An internal proxy for programmatic scroll interactions (`SwiftUI._ScrollViewProxy`).
public struct _ScrollViewProxy: Sendable {
    public init() {}

    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {}
}
