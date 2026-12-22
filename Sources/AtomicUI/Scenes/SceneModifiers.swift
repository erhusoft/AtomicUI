import Foundation
@_spi(Host) import AtomicCore
import AtomicKit
#if os(macOS)
import AppKit
#endif

#if os(macOS)
/// Runs `change` with AppKit's window.
@MainActor private func native(_ change: @escaping @MainActor (AppKit.NSWindow) -> Void) -> @MainActor (AtomicKit.NSWindow) -> Void {
    { window in change(window.ensureNativeAppKitWindow()) }
}
#endif

extension Scene {
    private func entry(_ change: @escaping @MainActor (inout _SceneEntry) -> Void) -> some Scene {
        #if os(macOS) || os(Windows)
        _EntryScene(base: self, change: change)
        #else
        self
        #endif
    }

    private func views(_ change: @escaping _SceneEnvironment) -> some Scene {
        entry { $0.environment.insert(change, at: 0) }
    }

    /// Sets an environment value for the views of the scene (`SwiftUI.Scene.environment(_:_:)`).
    public func environment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>, _ value: V) -> some Scene {
        views { $0[keyPath: keyPath] = value }
    }

    /// Changes an environment value for the views of the scene (`SwiftUI.Scene.transformEnvironment(_:transform:)`).
    public func transformEnvironment<V>(_ keyPath: WritableKeyPath<EnvironmentValues, V>,
                                        transform: @escaping (inout V) -> Void) -> some Scene {
        views { transform(&$0[keyPath: keyPath]) }
    }

    /// Gives an object to the views of the scene (`SwiftUI.Scene.environmentObject(_:)`).
    public func environmentObject<T: AnyObject>(_ object: T) -> some Scene {
        views { $0._setObject(object) }
    }

    /// Gives an observable object to the views of the scene (`SwiftUI.Scene.environment(_:)`).
    @_disfavoredOverload
    public func environment<T: AnyObject & Observable>(_ object: T?) -> some Scene {
        views { $0._setObject(object) }
    }

    /// Where `@AppStorage` keeps its values in the scene (`SwiftUI.Scene.defaultAppStorage(_:)`).
    public func defaultAppStorage(_ store: UserDefaults) -> some Scene {
        nonisolated(unsafe) let store = store
        return views { $0._defaultAppStorage = store }
    }

    /// Whether the scene shows a window when the app starts (`SwiftUI.Scene.defaultLaunchBehavior(_:)`).
    public func defaultLaunchBehavior(_ behavior: SceneLaunchBehavior) -> some Scene {
        entry { $0.launch = behavior }
    }

    /// Where in the screen the windows first appear (`SwiftUI.Scene.defaultPosition(_:)`).
    public func defaultPosition(_ position: UnitPoint) -> some Scene { entry { $0.position = position } }

    /// The size the windows first have (`SwiftUI.Scene.defaultSize(_:)`).
    public func defaultSize(_ size: AtomicGraphics.CGSize.PlatformValue) -> some Scene {
        let size = AtomicGraphics.CGSize(platformValue: size)
        return defaultSize(width: Double(size.width), height: Double(size.height))
    }

    /// The shortcut of the menu item that opens a window of the scene (`SwiftUI.Scene.keyboardShortcut(_:)`).
    public func keyboardShortcut(_ shortcut: KeyboardShortcut?) -> some Scene { entry { $0.shortcut = shortcut } }

    public func keyboardShortcut(_ key: KeyEquivalent, modifiers: EventModifiers = .command) -> some Scene {
        keyboardShortcut(KeyboardShortcut(key, modifiers: modifiers))
    }

    /// Runs an action when a value changes (`SwiftUI.Scene.onChange(of:initial:_:)`).
    public func onChange<V: Equatable>(of value: V, initial: Bool = false,
                                       _ action: @escaping (_ oldValue: V, _ newValue: V) -> Void) -> some Scene {
        if initial { action(value, value) }
        return _ChangeScene(base: self, value: value, action: action)
    }

    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some Scene {
        onChange(of: value, initial: initial) { _, _ in action() }
    }

    /// The windows keep no state between launches, so there is none to restore
    /// (`SwiftUI.Scene.restorationBehavior(_:)`).
    public func restorationBehavior(_ behavior: SceneRestorationBehavior) -> some Scene { self }

    /// macOS has no overlays of the system over a window (`SwiftUI.Scene.persistentSystemOverlays(_:)`).
    public func persistentSystemOverlays(_ preferredVisibility: Visibility) -> some Scene { self }

    #if os(macOS)
    /// How much above the others the windows are (`SwiftUI.Scene.windowLevel(_:)`).
    public func windowLevel(_ level: WindowLevel) -> some Scene {
        entry { $0.configure.append(native { $0.level = level.native }) }
    }

    /// Whether the windows can be made smaller or larger than their content
    /// (`SwiftUI.Scene.windowResizability(_:)`).
    public func windowResizability(_ resizability: WindowResizability) -> some Scene {
        entry { $0.configure.append(native { _WindowResizing.apply(resizability, to: $0) }) }
    }

    /// Whether the windows move when their background is dragged (`SwiftUI.Scene.windowBackgroundDragBehavior(_:)`).
    public func windowBackgroundDragBehavior(_ behavior: WindowInteractionBehavior) -> some Scene {
        entry { $0.configure.append(native { $0.isMovableByWindowBackground = behavior == .enabled }) }
    }

    /// What the windows are for the window manager (`SwiftUI.Scene.windowManagerRole(_:)`).
    public func windowManagerRole(_ role: WindowManagerRole) -> some Scene {
        entry {
            $0.configure.append(native { window in
                if role == .principal { window.collectionBehavior.insert(.fullScreenPrimary) }
                if role == .associated { window.collectionBehavior.insert(.fullScreenAuxiliary) }
            })
        }
    }
    #endif
}

/// The value of a scene the last time it was read.
private struct _ChangeScene<Base: Scene, Value: Equatable>: Scene {
    let base: Base
    let value: Value
    let action: (Value, Value) -> Void

    var body: some Scene { base }
}

#if os(macOS)
extension WindowLevel {
    var native: AppKit.NSWindow.Level {
        switch self {
        case .floating: .floating
        case .modalPanel: .modalPanel
        case .desktop: NSWindow.Level(rawValue: Int(CGWindowLevelForKey(.desktopWindow)))
        default: .normal
        }
    }
}

/// Keeps a window within the sizes its content can take.
@MainActor enum _WindowResizing {
    static func apply(_ resizability: WindowResizability, to window: AppKit.NSWindow) {
        guard resizability != .automatic, let content = window.contentView as? any _FittingView else { return }
        let smallest = content._fittingSize(width: 0, height: 0)
        window.contentMinSize = smallest
        if resizability == .contentSize {
            let largest = content._fittingSize(width: .infinity, height: .infinity)
            window.contentMaxSize = largest
        }
        let current = window.contentLayoutRect.size
        let fitted = AppKit.NSSize(width: min(max(current.width, smallest.width), window.contentMaxSize.width),
                            height: min(max(current.height, smallest.height), window.contentMaxSize.height))
        if fitted != current { window.setContentSize(fitted) }
    }
}

/// A hosted view that knows the size it takes for a proposal.
@MainActor protocol _FittingView: AppKit.NSView {
    func _fittingSize(width: Double, height: Double) -> AppKit.NSSize
}

extension NSHostingView: _FittingView {
    func _fittingSize(width: Double, height: Double) -> AppKit.NSSize {
        let size = calculateFittingSize(proposal: ProposedLayoutSize(width: width, height: height))
        // A side without a limit is as large as a window can be.
        return AppKit.NSSize(width: size.width.isFinite ? size.width : .greatestFiniteMagnitude,
                      height: size.height.isFinite ? size.height : .greatestFiniteMagnitude)
    }
}
#endif
