import Foundation
import struct AtomicGraphics.CGSize
import AtomicCore
import AtomicKit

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
    @MainActor @preconcurrency
    public func body(content: _SceneModifier_Content<Self>) -> Never {
        fatalError("\(Self.self) is a primitive _SceneModifier and has no body")
    }
}

public extension WindowToolbarStyle where Self == DefaultWindowToolbarStyle {
    static var automatic: DefaultWindowToolbarStyle { DefaultWindowToolbarStyle() }
}

public extension WindowToolbarStyle where Self == UnifiedWindowToolbarStyle {
    static var unified: UnifiedWindowToolbarStyle { UnifiedWindowToolbarStyle() }
    static func unified(showsTitle: Bool) -> UnifiedWindowToolbarStyle { UnifiedWindowToolbarStyle(showsTitle: showsTitle) }
}

public extension WindowToolbarStyle where Self == UnifiedCompactWindowToolbarStyle {
    static var unifiedCompact: UnifiedCompactWindowToolbarStyle { UnifiedCompactWindowToolbarStyle() }
    static func unifiedCompact(showsTitle: Bool) -> UnifiedCompactWindowToolbarStyle {
        UnifiedCompactWindowToolbarStyle(showsTitle: showsTitle)
    }
}

public extension WindowToolbarStyle where Self == ExpandedWindowToolbarStyle {
    static var expanded: ExpandedWindowToolbarStyle { ExpandedWindowToolbarStyle() }
}

// MARK: - Scene Modifiers

#if os(macOS) || os(Windows)
/// A scene wrapper that configures each `AtomicKit.NSWindow` created by `base`.
public struct _ConfiguredWindowScene<Base: Scene>: Scene, _SceneInternal {
    public let base: Base
    public let configure: @MainActor (AtomicKit.NSWindow) -> Void

    public var body: Never {
        fatalError("_ConfiguredWindowScene is a primitive scene")
    }

    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        let windows = base._makeAndPresentNativeWindows()
        for window in windows {
            configure(window)
            window.makeKeyAndOrderFront(nil)
        }
        return windows
    }
}
#endif

#if os(macOS) || os(Windows)
/// How a window looks with each style.
@MainActor enum _WindowStyling {
    static func apply(_ style: any WindowStyle, to window: AtomicKit.NSWindow) {
        switch style {
        case is HiddenTitleBarWindowStyle:
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            // The window stays as large as it was: its content takes the room of the bar.
            #if os(macOS)
            let frame = window.nativeAppKitWindow?.frame
            window.styleMask.insert(.fullSizeContentView)
            if let frame { window.nativeAppKitWindow?.setFrame(frame, display: false) }
            #else
            window.styleMask.insert(.fullSizeContentView)
            #endif
        case is PlainWindowStyle:
            window.styleMask = [.borderless, .resizable]
            window.titleVisibility = .hidden
            window.titlebarAppearsTransparent = true
            window.isMovableByWindowBackground = true
        case is TitleBarWindowStyle:
            window.titleVisibility = .visible
            window.titlebarAppearsTransparent = false
            window.styleMask.remove(.fullSizeContentView)
        default:
            break
        }
    }

    static func apply(_ style: any WindowToolbarStyle, to window: AtomicKit.NSWindow) {
        switch style {
        case let unified as UnifiedWindowToolbarStyle:
            window.toolbarStyle = .unified
            if !unified.showsTitle { window.titleVisibility = .hidden }
        case let compact as UnifiedCompactWindowToolbarStyle:
            window.toolbarStyle = .unifiedCompact
            if !compact.showsTitle { window.titleVisibility = .hidden }
        case is ExpandedWindowToolbarStyle:
            window.toolbarStyle = .expanded
        default:
            window.toolbarStyle = .automatic
        }
    }
}
#endif

nonisolated extension View {
    /// The style of the windows that the views within open (`SwiftUI.View.presentedWindowStyle(_:)`).
    nonisolated public func presentedWindowStyle<S: WindowStyle>(_ style: S) -> some View {
        transformEnvironment(\.openWindow) { $0.styles.window = style }
    }

    /// The style of the toolbars of the windows that the views within open
    /// (`SwiftUI.View.presentedWindowToolbarStyle(_:)`).
    nonisolated public func presentedWindowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> some View {
        transformEnvironment(\.openWindow) { $0.styles.toolbar = style }
    }
}

public extension Scene {
    /// Sets the style for windows created by this scene (`SwiftUI.Scene.windowStyle(_:)`).
    func windowStyle<S: WindowStyle>(_ style: S) -> some Scene {
        #if os(macOS) || os(Windows)
        _ConfiguredWindowScene(base: self) { _WindowStyling.apply(style, to: $0) }
        #else
        self
        #endif
    }

    /// Sets the style for toolbars in windows created by this scene (`SwiftUI.Scene.windowToolbarStyle(_:)`).
    func windowToolbarStyle<S: WindowToolbarStyle>(_ style: S) -> some Scene {
        #if os(macOS) || os(Windows)
        _ConfiguredWindowScene(base: self) { _WindowStyling.apply(style, to: $0) }
        #else
        self
        #endif
    }

    /// Sets the initial content size for windows created by this scene (`SwiftUI.Scene.defaultSize(width:height:)`).
    func defaultSize(width: Double, height: Double) -> some Scene {
        #if os(macOS) || os(Windows)
        _ConfiguredWindowScene(base: self) { window in
            window.setContentSize(AtomicGraphics.CGSize(width: width, height: height))
        }
        #else
        self
        #endif
    }

    /// Applies a scene modifier to this scene.
    func modifier<M: _SceneModifier>(_ modifier: M) -> some Scene {
        modifier.body(content: _SceneModifier_Content<M>(scene: self))
    }
}
