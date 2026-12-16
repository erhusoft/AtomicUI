import Foundation
import AtomicCore

// MARK: - _LimitedAvailabilitySceneMarker

/// A marker for scenes with limited platform availability (`SwiftUI._LimitedAvailabilitySceneMarker`).
public protocol _LimitedAvailabilitySceneMarker {}

// MARK: - WindowStyle Protocol

/// A specification for the appearance and behavior of windows (`SwiftUI.WindowStyle`).
public protocol WindowStyle: Sendable {
    associatedtype _Body: View = Never
}

// MARK: - Built-in Window Styles

/// The default window style (`SwiftUI.DefaultWindowStyle`).
public struct DefaultWindowStyle: WindowStyle {
    public init() {}
}

/// A window style with a hidden title bar (`SwiftUI.HiddenTitleBarWindowStyle`).
public struct HiddenTitleBarWindowStyle: WindowStyle {
    public init() {}
}

/// A plain window style with no chrome (`SwiftUI.PlainWindowStyle`).
public struct PlainWindowStyle: WindowStyle {
    public init() {}
}

/// A window style that includes a standard title bar (`SwiftUI.TitleBarWindowStyle`).
public struct TitleBarWindowStyle: WindowStyle {
    public init() {}
}

public extension WindowStyle where Self == DefaultWindowStyle {
    static var automatic: DefaultWindowStyle { DefaultWindowStyle() }
}

public extension WindowStyle where Self == HiddenTitleBarWindowStyle {
    static var hiddenTitleBar: HiddenTitleBarWindowStyle { HiddenTitleBarWindowStyle() }
}

public extension WindowStyle where Self == PlainWindowStyle {
    static var plain: PlainWindowStyle { PlainWindowStyle() }
}

public extension WindowStyle where Self == TitleBarWindowStyle {
    static var titleBar: TitleBarWindowStyle { TitleBarWindowStyle() }
}

// MARK: - _SceneModifier and _SceneModifier_Content

/// A content wrapper for scenes modified by `_SceneModifier` (`SwiftUI._SceneModifier_Content`).
public struct _SceneModifier_Content<Modifier: _SceneModifier>: Scene {
    public let scene: Any

    public init(scene: Any) {
        self.scene = scene
    }

    public var body: Never {
        fatalError("_SceneModifier_Content has no body")
    }
}

/// A modifier that can be applied to a scene (`SwiftUI._SceneModifier`).
public protocol _SceneModifier {
    associatedtype Body: Scene
    @MainActor @SceneBuilder func body(content: _SceneModifier_Content<Self>) -> Self.Body
}

extension _SceneModifier where Self.Body == Never {
    @MainActor
    public func body(content: _SceneModifier_Content<Self>) -> Never {
        fatalError("\(Self.self) is a primitive _SceneModifier and has no body")
    }
}

public extension WindowToolbarStyle where Self == DefaultWindowToolbarStyle {
    static var automatic: DefaultWindowToolbarStyle { DefaultWindowToolbarStyle() }
}

public extension WindowToolbarStyle where Self == UnifiedWindowToolbarStyle {
    static var unified: UnifiedWindowToolbarStyle { UnifiedWindowToolbarStyle() }
}

public extension WindowToolbarStyle where Self == UnifiedCompactWindowToolbarStyle {
    static var unifiedCompact: UnifiedCompactWindowToolbarStyle { UnifiedCompactWindowToolbarStyle() }
}

public extension WindowToolbarStyle where Self == ExpandedWindowToolbarStyle {
    static var expanded: ExpandedWindowToolbarStyle { ExpandedWindowToolbarStyle() }
}

// MARK: - Scene Modifiers

public extension Scene {
    /// Sets the style for windows created by this scene.
    func windowStyle<S: WindowStyle>(_ style: S) -> some Scene {
        self
    }

    /// Sets the style for toolbars in windows created by this scene.
    func windowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> some Scene {
        self
    }

    /// Applies a scene modifier to this scene.
    func modifier<M: _SceneModifier>(_ modifier: M) -> some Scene {
        modifier.body(content: _SceneModifier_Content<M>(scene: self))
    }
}
