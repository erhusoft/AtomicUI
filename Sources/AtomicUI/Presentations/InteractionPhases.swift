import Foundation
@_exported import AtomicCore

/// An indication of a scene's operational state (`SwiftUI.ScenePhase`).
public enum ScenePhase: Comparable, Hashable, Sendable {
    /// The scene is in the background and not visible to the user.
    case background

    /// The scene is visible but not receiving user events (e.g. obscured or in transition).
    case inactive

    /// The scene is in the foreground and interactive.
    case active
}

/// The phase of a continuous hover gesture (`SwiftUI.HoverPhase`).
public enum HoverPhase: Hashable, Sendable {
    /// The pointer is hovering within the view at the specified location.
    case active(CGPoint)

    /// The pointer has exited the view.
    case ended

    /// Whether the hover phase is currently active.
    public var isHovering: Bool {
        switch self {
        case .active: return true
        case .ended: return false
        }
    }
}

/// The result of a drag-and-drop operation (`SwiftUI.DropOperation`).
public enum DropOperation: Hashable, Sendable {
    /// The drop operation was cancelled.
    case cancel

    /// The drop operation is forbidden.
    case forbidden

    /// The drop operation copies data to the destination.
    case copy

    /// The drop operation moves data to the destination.
    case move
}

/// The size of rows in a sidebar list (`SwiftUI.SidebarRowSize`).
public enum SidebarRowSize: CaseIterable, Hashable, Sendable {
    case small
    case medium
    case large
}

/// The phases of a scroll transition applied to a view (`SwiftUI.ScrollTransitionPhase`).
public enum ScrollTransitionPhase: Hashable, Sendable {
    /// The view is entering the visible scroll area from the top or leading edge.
    case topLeading

    /// The view is centered or settled within the visible scroll area.
    case identity

    /// The view is leaving the visible scroll area toward the bottom or trailing edge.
    case bottomTrailing

    /// Whether the view is in its identity (rest) position.
    public var isIdentity: Bool {
        self == .identity
    }

    /// The numeric value corresponding to the phase.
    public var value: Double {
        switch self {
        case .topLeading: return -1.0
        case .identity: return 0.0
        case .bottomTrailing: return 1.0
        }
    }
}

extension EnvironmentValues {
    private struct ScenePhaseKey: EnvironmentKey {
        static let defaultValue: ScenePhase = .active
    }

    private struct SidebarRowSizeKey: EnvironmentKey {
        static let defaultValue: SidebarRowSize = .medium
    }

    /// The current operational state of the scene.
    public var scenePhase: ScenePhase {
        get { self[ScenePhaseKey.self] }
        set { self[ScenePhaseKey.self] = newValue }
    }

    /// The size of rows in a sidebar list.
    public var sidebarRowSize: SidebarRowSize {
        get { self[SidebarRowSizeKey.self] }
        set { self[SidebarRowSizeKey.self] = newValue }
    }
}

extension View {
    /// Runs `action` with whether the pointer is over this view, when that changes.
    public func onHover(perform action: @escaping (Bool) -> Void) -> some View {
        _onHover { place, changed in
            if changed { action(place != nil) }
        }
    }

    /// Applies a continuous hover action to this view. Places are given within the view, whatever
    /// `coordinateSpace` asks for.
    public func onContinuousHover(coordinateSpace: CoordinateSpace = .local, perform action: @escaping (HoverPhase) -> Void) -> some View {
        _onHover { place, _ in
            action(place.map { .active(CGPoint(x: $0.x, y: $0.y)) } ?? .ended)
        }
    }

    /// Sets the size of sidebar rows for this view hierarchy.
    public func sidebarRowSize(_ size: SidebarRowSize) -> some View {
        environment(\.sidebarRowSize, size)
    }

    /// Configures transition effects as this view scrolls in and out of the visible area.
    public func scrollTransition(transition: @escaping (EmptyView, ScrollTransitionPhase) -> some View) -> some View {
        modifier(_ScrollTransitionModifier())
    }
}

private struct _ScrollTransitionModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
    }
}
