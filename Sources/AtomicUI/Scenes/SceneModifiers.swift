import Foundation
#if os(Windows)
import Observation
#endif
@_spi(Host) import AtomicCore
import AtomicKit
import struct AtomicGraphics.CGSize
#if os(macOS)
import AppKit
#endif

#if os(macOS)
/// Runs `change` with AppKit's window.
@MainActor private func native(_ change: @escaping @MainActor (AppKit.NSWindow) -> Void) -> @MainActor (AtomicKit.NSWindow) -> Void {
    { window in change(window) }
}
#endif

extension Scene {
    private func entry(_ change: @escaping @MainActor (inout _SceneEntry) -> Void) -> some Scene {
        _EntryScene(base: self, change: change)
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

    /// The same keys in every language (`SwiftUI.Scene.keyboardShortcut(_:modifiers:localization:)`).
    public func keyboardShortcut(
        _ key: KeyEquivalent, modifiers: EventModifiers = .command, localization: KeyboardShortcut.Localization
    ) -> some Scene { keyboardShortcut(key, modifiers: modifiers) }

    /// Runs an action when a value changes (`SwiftUI.Scene.onChange(of:initial:_:)`).
    public func onChange<V: Equatable>(of value: V, initial: Bool = false,
                                       _ action: @escaping (_ oldValue: V, _ newValue: V) -> Void) -> some Scene {
        _ChangeScene(base: self, value: value, runsAtStart: initial, action: action)
    }

    public func onChange<V: Equatable>(of value: V, initial: Bool = false, _ action: @escaping () -> Void) -> some Scene {
        onChange(of: value, initial: initial) { _, _ in action() }
    }

    /// Controls whether the system restores windows of this scene across launches
    /// (`SwiftUI.Scene.restorationBehavior(_:)`).
    public func restorationBehavior(_ behavior: SceneRestorationBehavior) -> some Scene {
        #if os(macOS)
        entry {
            $0.configure.append(native { window in
                window.isRestorable = behavior != .disabled
                if behavior == .disabled { window.setFrameAutosaveName("") }
            })
        }
        #else
        self
        #endif
    }

    /// macOS has no overlays of the system over a window (`SwiftUI.Scene.persistentSystemOverlays(_:)`).
    public func persistentSystemOverlays(_ preferredVisibility: Visibility) -> some Scene { self }

    /// How much above the others the windows are (`SwiftUI.Scene.windowLevel(_:)`).
    public func windowLevel(_ level: WindowLevel) -> some Scene {
        #if os(macOS)
        entry { $0.configure.append(native { $0.level = level.native }) }
        #else
        entry {
            $0.configure.append { window in
                // The levels of AppKit: that of the desktop is under all the others.
                window.level = switch level {
                case .floating: .floating
                case .modalPanel: .modalPanel
                case .desktop: NSWindow.Level(rawValue: Int(Int32.min) + 20)
                default: .normal
                }
            }
        }
        #endif
    }

    /// Whether the windows can be made smaller or larger than their content
    /// (`SwiftUI.Scene.windowResizability(_:)`).
    public func windowResizability(_ resizability: WindowResizability) -> some Scene {
        #if os(macOS)
        entry { $0.configure.append(native { _WindowResizing.apply(resizability, to: $0) }) }
        #else
        entry { $0.configure.append { _WindowResizing.apply(resizability, to: $0) } }
        #endif
    }

    /// Whether the windows move when their background is dragged (`SwiftUI.Scene.windowBackgroundDragBehavior(_:)`).
    public func windowBackgroundDragBehavior(_ behavior: WindowInteractionBehavior) -> some Scene {
        #if os(macOS)
        entry { $0.configure.append(native { $0.isMovableByWindowBackground = behavior == .enabled }) }
        #else
        entry { $0.configure.append { $0.isMovableByWindowBackground = behavior == .enabled } }
        #endif
    }

    /// What the windows are for the window manager (`SwiftUI.Scene.windowManagerRole(_:)`).
    public func windowManagerRole(_ role: WindowManagerRole) -> some Scene {
        #if os(macOS)
        entry {
            $0.configure.append(native { window in
                if role == .principal { window.collectionBehavior.insert(.fullScreenPrimary) }
                if role == .associated { window.collectionBehavior.insert(.fullScreenAuxiliary) }
            })
        }
        #elseif os(Windows)
        entry {
            $0.configure.append { window in
                if role == .associated { window.level = .floating }
                else if role == .principal { window.level = .normal }
            }
        }
        #else
        self
        #endif
    }
}

/// The value of a scene the last time it was read.
private struct _ChangeScene<Base: Scene, Value: Equatable>: Scene {
    let base: Base
    let value: Value
    let runsAtStart: Bool
    let action: (Value, Value) -> Void

    var body: some Scene { base }
}

/// A value that a scene follows, compared with what it was when the scenes were read before.
struct _SceneChange {
    let value: Any
    let runsAtStart: Bool
    /// Does the action if the value was another one.
    let compare: (_ before: Any?) -> Void
}

extension _ChangeScene: _SceneInternal, _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        let (value, action) = (value, action)
        _SceneRegistry.shared.changes.append(_SceneChange(value: value, runsAtStart: runsAtStart) { before in
            let old = before as? Value ?? value
            if before == nil || old != value { action(old, value) }
        })
        return base._sceneEntries()
    }

    func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        if runsAtStart { action(value, value) }
        return base._makeAndPresentNativeWindows()
    }
}

extension Scene {
    /// (`SwiftUI.Scene.onChange(of:perform:)`)
    @available(macOS, deprecated: 14.0, message: "Use `onChange` with a two or zero parameter action closure instead.")
    public func onChange<V: Equatable>(of value: V, perform action: @escaping (_ newValue: V) -> Void) -> some Scene {
        onChange(of: value) { _, new in action(new) }
    }

    /// The events from outside the app that open a window of the scene
    /// (`SwiftUI.Scene.handlesExternalEvents(matching:)`).
    public func handlesExternalEvents(matching conditions: Set<String>) -> some Scene {
        entry { $0.externalEvents = conditions }
    }

    /// Where the windows go the first time (`SwiftUI.Scene.defaultWindowPlacement(_:)`).
    public func defaultWindowPlacement(
        _ makePlacement: @escaping (_ content: WindowLayoutRoot, _ context: WindowPlacementContext) -> WindowPlacement
    ) -> some Scene {
        nonisolated(unsafe) let makePlacement = makePlacement
        return entry { $0.placement = { makePlacement($0, $1) } }
    }

    /// Where the windows go when they are zoomed (`SwiftUI.Scene.windowIdealPlacement(_:)`).
    public func windowIdealPlacement(
        _ makePlacement: @escaping (_ content: WindowLayoutRoot, _ context: WindowPlacementContext) -> WindowPlacement
    ) -> some Scene {
        nonisolated(unsafe) let makePlacement = makePlacement
        return entry { $0.idealPlacement = { makePlacement($0, $1) } }
    }

    /// The size the windows take when they are zoomed (`SwiftUI.Scene.windowIdealSize(_:)`).
    public func windowIdealSize(_ idealSize: WindowIdealSize) -> some Scene {
        entry { entry in
            switch idealSize {
            case .fitToContent: entry.idealPlacement = { content, _ in WindowPlacement(size: content.sizeThatFits(.unspecified)) }
            case .maximum: entry.idealPlacement = { _, context in
                WindowPlacement(x: context.defaultDisplay.visibleRect.minX, y: context.defaultDisplay.visibleRect.minY,
                                width: context.defaultDisplay.visibleRect.width, height: context.defaultDisplay.visibleRect.height)
            }
            default: entry.idealPlacement = nil
            }
        }
    }

    /// Whether the toolbars show the titles of their items (`SwiftUI.Scene.windowToolbarLabelStyle(fixed:)`).
    public func windowToolbarLabelStyle(fixed: ToolbarLabelStyle) -> some Scene {
        #if os(macOS)
        entry {
            $0.configure.append(native { window in
                window.toolbar?.displayMode = fixed.displayMode
                window.toolbar?.allowsDisplayModeCustomization = false
            })
        }
        .views { $0._toolbarLabelStyle = fixed }
        #else
        views { $0._toolbarLabelStyle = fixed }
        #endif
    }

    public func windowToolbarLabelStyle(_ toolbarLabelStyle: Binding<ToolbarLabelStyle>) -> some Scene {
        let style = toolbarLabelStyle.wrappedValue
        #if os(macOS)
        return entry { $0.configure.append(native { $0.toolbar?.displayMode = style.displayMode }) }
            .views { $0._toolbarLabelStyle = style }
        #else
        return views { $0._toolbarLabelStyle = style }
        #endif
    }

    /// Shows `icon` in the dialogs of the scene (`SwiftUI.Scene.dialogIcon(_:)`).
    public func dialogIcon(_ icon: Image?) -> some Scene { views { $0._dialogSettings.icon = icon } }

    /// Sets how serious the dialogs of the scene are (`SwiftUI.Scene.dialogSeverity(_:)`).
    public func dialogSeverity(_ severity: DialogSeverity) -> some Scene {
        views { $0._dialogSettings.isCritical = severity == .critical }
    }

    /// Lets the user ask the dialogs of the scene not to be shown again
    /// (`SwiftUI.Scene.dialogSuppressionToggle(_:isSuppressed:)`).
    public func dialogSuppressionToggle(_ label: Text, isSuppressed: Binding<Bool>) -> some Scene {
        views { $0._dialogSettings.suppression = (label, isSuppressed) }
    }

    /// (`SwiftUI.Scene.dialogSuppressionToggle(_:isSuppressed:)`)
    public func dialogSuppressionToggle(_ titleKey: LocalizedStringKey, isSuppressed: Binding<Bool>) -> some Scene {
        dialogSuppressionToggle(Text(titleKey), isSuppressed: isSuppressed)
    }

    /// (`SwiftUI.Scene.dialogSuppressionToggle(_:isSuppressed:)`)
    @_disfavoredOverload
    public func dialogSuppressionToggle<S: StringProtocol>(_ title: S, isSuppressed: Binding<Bool>) -> some Scene {
        dialogSuppressionToggle(Text(title), isSuppressed: isSuppressed)
    }

    /// (`SwiftUI.Scene.dialogSuppressionToggle(isSuppressed:)`)
    public func dialogSuppressionToggle(isSuppressed: Binding<Bool>) -> some Scene {
        dialogSuppressionToggle(Text(verbatim: "Don’t ask again"), isSuppressed: isSuppressed)
    }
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
        guard let content = window.contentView as? any _FittingView else { return }
        content.resizability = resizability
        guard resizability != .automatic else { return }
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
    func _fittingSize(_ proposal: ProposedLayoutSize) -> AppKit.NSSize
    /// Keeps the window within the sizes of the content when these change.
    var resizability: WindowResizability? { get set }
}

extension _FittingView {
    func _fittingSize(width: Double, height: Double) -> AppKit.NSSize {
        _fittingSize(ProposedLayoutSize(width: width, height: height))
    }
}

extension NSHostingView: _ExternalEventsReading {
    var externalEvents: _ExternalEvents? { graphHost?.readRootPreference(_ExternalEventsKey.self) ?? nil }
}

extension NSHostingView: _FittingView {
    func _fittingSize(_ proposal: ProposedLayoutSize) -> AppKit.NSSize {
        let size = calculateFittingSize(proposal: proposal)
        // A side without a limit is as large as a window can be.
        return AppKit.NSSize(width: size.width.isFinite ? size.width : .greatestFiniteMagnitude,
                      height: size.height.isFinite ? size.height : .greatestFiniteMagnitude)
    }
}
#elseif os(Windows)
/// Keeps a window within the sizes its content can take.
@MainActor enum _WindowResizing {
    static func apply(_ resizability: WindowResizability, to window: AtomicKit.NSWindow) {
        guard let content = window.contentView as? any _FittingView else { return }
        content.resizability = resizability
        guard resizability != .automatic else { return }
        let smallest = content._fittingSize(width: 0, height: 0)
        window.minSize = smallest
        if resizability == .contentSize {
            let largest = content._fittingSize(width: .infinity, height: .infinity)
            window.maxSize = largest
        }
        let current = window.frame.size
        let fitted = NSSize(width: min(max(current.width, smallest.width), window.maxSize.width),
                            height: min(max(current.height, smallest.height), window.maxSize.height))
        if fitted != current { window.setContentSize(fitted) }
    }
}

/// A hosted view that knows the size it takes for a proposal.
@MainActor protocol _FittingView: AtomicKit.NSView {
    func _fittingSize(_ proposal: ProposedLayoutSize) -> NSSize
    /// Keeps the window within the sizes of the content when these change.
    var resizability: WindowResizability? { get set }
}

extension _FittingView {
    func _fittingSize(width: Double, height: Double) -> NSSize {
        _fittingSize(ProposedLayoutSize(width: width, height: height))
    }
}

extension NSHostingView: _FittingView {
    func _fittingSize(_ proposal: ProposedLayoutSize) -> NSSize {
        let size = calculateFittingSize(proposal: proposal)
        return NSSize(width: size.width.isFinite ? size.width : .greatestFiniteMagnitude,
                      height: size.height.isFinite ? size.height : .greatestFiniteMagnitude)
    }
}
#endif
