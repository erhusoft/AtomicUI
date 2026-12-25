import Foundation
@_spi(Host) import AtomicCore

// MARK: - Margins, anchors and clipping

nonisolated extension View {
    /// Leaves room around the content of the scroll views within, or around their indicators
    /// (`SwiftUI.View.contentMargins(_:_:for:)`).
    nonisolated public func contentMargins(
        _ edges: Edge.Set = .all, _ insets: EdgeInsets, for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        transformEnvironment(\._scrollSettings) { settings in
            func apply(_ margins: inout EdgeInsets) {
                if edges.contains(.top) { margins.top = insets.top }
                if edges.contains(.leading) { margins.leading = insets.leading }
                if edges.contains(.bottom) { margins.bottom = insets.bottom }
                if edges.contains(.trailing) { margins.trailing = insets.trailing }
            }
            if placement != .scrollIndicators { apply(&settings.contentMargins) }
            if placement != .scrollContent { apply(&settings.indicatorMargins) }
        }
    }

    /// (`SwiftUI.View.contentMargins(_:_:for:)`)
    nonisolated public func contentMargins(
        _ edges: Edge.Set = .all, _ length: CGFloat?, for placement: ContentMarginPlacement = .automatic
    ) -> some View {
        let length = Double(length ?? 0)
        return contentMargins(edges, EdgeInsets(top: length, leading: length, bottom: length, trailing: length), for: placement)
    }

    /// (`SwiftUI.View.contentMargins(_:for:)`)
    nonisolated public func contentMargins(_ length: CGFloat, for placement: ContentMarginPlacement = .automatic) -> some View {
        contentMargins(.all, length, for: placement)
    }

    /// Shows this part of the content at first, and keeps it in place when sizes change
    /// (`SwiftUI.View.defaultScrollAnchor(_:)`).
    nonisolated public func defaultScrollAnchor(_ anchor: UnitPoint?) -> some View {
        transformEnvironment(\._scrollSettings) {
            $0.initialAnchor = anchor
            $0.sizeChangesAnchor = anchor
            $0.alignmentAnchor = anchor
        }
    }

    /// The same for one of the things the anchor decides (`SwiftUI.View.defaultScrollAnchor(_:for:)`).
    nonisolated public func defaultScrollAnchor(_ anchor: UnitPoint?, for role: ScrollAnchorRole) -> some View {
        transformEnvironment(\._scrollSettings) {
            switch role {
            case .initialOffset: $0.initialAnchor = anchor
            case .sizeChanges: $0.sizeChangesAnchor = anchor
            default: $0.alignmentAnchor = anchor
            }
        }
    }

    /// Lets the content of the scroll views within be seen outside them (`SwiftUI.View.scrollClipDisabled(_:)`).
    nonisolated public func scrollClipDisabled(_ disabled: Bool = true) -> some View {
        transformEnvironment(\._scrollSettings) { $0.isClipDisabled = disabled }
    }

    /// Calls `action` when the scroll views within start or stop moving, with where they are
    /// (`SwiftUI.View.onScrollPhaseChange(_:)`).
    nonisolated public func onScrollPhaseChange(
        _ action: @escaping (_ oldPhase: ScrollPhase, _ newPhase: ScrollPhase, _ context: ScrollPhaseChangeContext) -> Void
    ) -> some View {
        _onScrollPhaseChange { action($0, $1, ScrollPhaseChangeContext(geometry: $2)) }
    }
}

// MARK: - Transitions

nonisolated extension View {
    /// Changes how this view is drawn as it comes into and goes out of the scroll view around it
    /// (`SwiftUI.View.scrollTransition(_:axis:transition:)`).
    nonisolated public func scrollTransition<Effect: VisualEffect>(
        _ configuration: ScrollTransitionConfiguration = .interactive, axis: Axis? = nil,
        transition: @escaping @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> Effect
    ) -> some View {
        scrollTransition(topLeading: configuration, bottomTrailing: configuration, axis: axis, transition: transition)
    }

    /// The same with a transition of its own on each side
    /// (`SwiftUI.View.scrollTransition(topLeading:bottomTrailing:axis:transition:)`).
    nonisolated public func scrollTransition<Effect: VisualEffect>(
        topLeading: ScrollTransitionConfiguration, bottomTrailing: ScrollTransitionConfiguration, axis: Axis? = nil,
        transition: @escaping @Sendable (EmptyVisualEffect, ScrollTransitionPhase) -> Effect
    ) -> some View {
        modifier(_ScrollTransitionModifier<Effect>(
            axis: axis, topLeading: topLeading.side(of: Effect.self), bottomTrailing: bottomTrailing.side(of: Effect.self)
        ) { phase in
            transition(EmptyVisualEffect(), phase < 0 ? .topLeading : phase > 0 ? .bottomTrailing : .identity)
        })
    }
}

// MARK: - Settings

private struct VerticalBounceKey: EnvironmentKey { static let defaultValue = ScrollBounceBehavior.automatic }
private struct HorizontalBounceKey: EnvironmentKey { static let defaultValue = ScrollBounceBehavior.automatic }
private struct DismissesKeyboardKey: EnvironmentKey { static let defaultValue = ScrollDismissesKeyboardMode.automatic }
private struct ScrollContentBackgroundKey: EnvironmentKey { static let defaultValue = Visibility.automatic }

extension EnvironmentValues {
    /// How scroll views bounce up and down (`SwiftUI.EnvironmentValues.verticalScrollBounceBehavior`).
    public var verticalScrollBounceBehavior: ScrollBounceBehavior {
        get { self[VerticalBounceKey.self] }
        set { self[VerticalBounceKey.self] = newValue }
    }

    /// How scroll views bounce sideways (`SwiftUI.EnvironmentValues.horizontalScrollBounceBehavior`).
    public var horizontalScrollBounceBehavior: ScrollBounceBehavior {
        get { self[HorizontalBounceKey.self] }
        set { self[HorizontalBounceKey.self] = newValue }
    }

    /// How scrolling puts a software keyboard away (`SwiftUI.EnvironmentValues.scrollDismissesKeyboardMode`).
    public var scrollDismissesKeyboardMode: ScrollDismissesKeyboardMode {
        get { self[DismissesKeyboardKey.self] }
        set { self[DismissesKeyboardKey.self] = newValue }
    }

    var _scrollContentBackground: Visibility {
        get { self[ScrollContentBackgroundKey.self] }
        set { self[ScrollContentBackgroundKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets whether the content of the scroll views within goes past its ends when the trackpad pulls it. On a Mac it
    /// always does but with `.basedOnSize`, where it never does whatever its size, as in SwiftUI of macOS 15.8 [O]
    /// (`SwiftUI.View.scrollBounceBehavior(_:axes:)`).
    nonisolated public func scrollBounceBehavior(_ behavior: ScrollBounceBehavior, axes: Axis.Set = [.vertical]) -> some View {
        transformEnvironment(\.self) {
            if axes.contains(.vertical) { $0.verticalScrollBounceBehavior = behavior }
            if axes.contains(.horizontal) { $0.horizontalScrollBounceBehavior = behavior }
        }
    }

    /// Sets how scrolling puts a software keyboard away, which a Mac has not
    /// (`SwiftUI.View.scrollDismissesKeyboard(_:)`).
    nonisolated public func scrollDismissesKeyboard(_ mode: ScrollDismissesKeyboardMode) -> some View {
        environment(\.scrollDismissesKeyboardMode, mode)
    }

    /// Shows or hides the background of the lists, forms and text editors within
    /// (`SwiftUI.View.scrollContentBackground(_:)`).
    nonisolated public func scrollContentBackground(_ visibility: Visibility) -> some View {
        environment(\._scrollContentBackground, visibility)
    }

    /// Flashes the scroll indicators, which are always drawn here while there is something to scroll
    /// (`SwiftUI.View.scrollIndicatorsFlash(onAppear:)`).
    nonisolated public func scrollIndicatorsFlash(onAppear: Bool) -> some View { self }

    /// (`SwiftUI.View.scrollIndicatorsFlash(trigger:)`)
    nonisolated public func scrollIndicatorsFlash(trigger value: some Equatable) -> some View { self }

    /// Pads the edges of this view that touch those of its window as the system does (`SwiftUI.View.scenePadding(_:)`).
    nonisolated public func scenePadding(_ edges: Edge.Set = .all) -> some View { padding(edges, 20) }

    /// (`SwiftUI.View.scenePadding(_:edges:)`)
    nonisolated public func scenePadding(_ padding: ScenePadding, edges: Edge.Set = .all) -> some View {
        self.padding(edges, 20)
    }
}
