import Foundation
import AtomicCore
import AtomicKit
import Observation
#if os(macOS)
import class AppKit.NSScreen
import class AppKit.NSWindow
#endif

/// Changes to the environment of the views of a scene.
typealias _SceneEnvironment = (inout EnvironmentValues) -> Void

#if os(macOS) || os(Windows)
/// One scene of an app: how to make its windows, and what its modifiers say of them.
@MainActor struct _SceneEntry {
    enum Kind { case group, single, utility, settings, other }

    var kind: Kind
    var id: String?
    var title: String
    /// The type of the values its windows are for.
    var valueType: Any.Type?
    var launch = SceneLaunchBehavior.automatic
    var position: UnitPoint?
    var shortcut: KeyboardShortcut?
    var environment: [_SceneEnvironment] = []
    var configure: [@MainActor (AtomicKit.NSWindow) -> Void] = []
    /// Makes a window for a value, with changes to the environment of its content.
    let make: @MainActor (Any?, @escaping _SceneEnvironment) -> [AtomicKit.NSWindow]

    /// Makes a window with all that the modifiers say, not yet on the screen.
    func makeWindows(for value: Any? = nil) -> [AtomicKit.NSWindow] {
        let environment = environment
        let windows = make(value) { values in environment.forEach { $0(&values) } }
        for window in windows { configure.forEach { $0(window) } }
        return windows
    }
}

/// A scene that tells its entries instead of being read through its body.
@MainActor protocol _SceneEntryProviding {
    func _entries() -> [_SceneEntry]
}

extension Scene {
    @MainActor func _sceneEntries() -> [_SceneEntry] {
        if let provider = self as? any _SceneEntryProviding { return provider._entries() }
        if let primitive = self as? any _SceneInternal {
            return [_SceneEntry(kind: .other, title: "", make: { _, _ in primitive._makeAndPresentNativeWindows() })]
        }
        return Body.self == Never.self ? [] : body._sceneEntries()
    }
}

/// The scenes of the running app and the windows each has open: what `openWindow` and `dismissWindow` act on.
@MainActor final class _SceneRegistry {
    static let shared = _SceneRegistry()

    private struct Open {
        let entry: Int
        let value: AnyHashable?
        let window: AtomicKit.NSWindow
    }

    private(set) var entries: [_SceneEntry] = []
    private var windows: [Open] = []

    /// Takes the scenes of an app and opens the ones shown at launch: the first that has a window, unless others ask
    /// to be shown or that one asks not to.
    @discardableResult
    func launch(_ scenes: [_SceneEntry]) -> [AtomicKit.NSWindow] {
        entries = scenes
        windows = []
        var opened: [AtomicKit.NSWindow] = []
        let first = scenes.firstIndex { $0.kind == .group && $0.valueType == nil || $0.kind == .single }
        for (index, entry) in scenes.enumerated() {
            switch entry.kind {
            case .other:
                opened += entry.makeWindows()
            case .settings:
                _SettingsWindowManager.shared.register { entry.makeWindows()[0] }
            case .group, .single, .utility:
                let isShown = entry.launch == .automatic ? index == first : entry.launch == .presented
                if isShown { opened += open(index, value: nil) }
            }
        }
        return opened
    }

    func openWindow(id: String?, value: AnyHashable?) {
        let type = value.map { Swift.type(of: $0.base) as Any.Type }
        let index = entries.firstIndex { entry in
            if let id, entry.id != id { return false }
            if entry.kind == .settings || entry.kind == .other { return false }
            guard let type else { return true }
            return entry.valueType.map { $0 == type } ?? false
        }
        guard let index else { return }
        open(index, value: value)
    }

    @discardableResult
    private func open(_ index: Int, value: AnyHashable?) -> [AtomicKit.NSWindow] {
        forgetClosed()
        let entry = entries[index]
        // A group opens another window each time, but one only for each value.
        if entry.kind != .group || value != nil,
           let existing = windows.first(where: { $0.entry == index && $0.value == value }) {
            existing.window.makeKeyAndOrderFront(nil)
            return [existing.window]
        }
        let made = entry.makeWindows(for: value?.base)
        for window in made {
            window.isReleasedWhenClosed = false
            place(window, at: entry.position)
            window.makeKeyAndOrderFront(nil)
            windows.append(Open(entry: index, value: value, window: window))
        }
        return made
    }

    private func place(_ window: AtomicKit.NSWindow, at position: UnitPoint?) {
        #if os(macOS)
        guard let native = window.nativeAppKitWindow, let screen = native.screen ?? AppKit.NSScreen.main else {
            return window.center()
        }
        if let position {
            let area = screen.visibleFrame, size = native.frame.size
            native.setFrameOrigin(NSPoint(x: area.minX + (area.width - size.width) * position.x,
                                          y: area.minY + (area.height - size.height) * (1 - position.y)))
        } else if let last = windows.last?.window.nativeAppKitWindow, last.isVisible {
            // Each window a little below the last one, as AppKit's are.
            native.setFrameTopLeftPoint(last.cascadeTopLeft(from: NSPoint(x: last.frame.minX, y: last.frame.maxY)))
        } else {
            window.center()
        }
        #else
        window.center()
        #endif
    }

    func dismissWindow(id: String?, value: AnyHashable?) {
        forgetClosed()
        let closing = windows.filter { open in
            (id == nil || entries[open.entry].id == id) && (value == nil || open.value == value)
        }
        for open in closing { open.window.close() }
        forgetClosed()
    }

    private func forgetClosed() {
        #if os(macOS)
        windows.removeAll { open in
            guard let native = open.window.nativeAppKitWindow else { return true }
            return !native.isVisible && !native.isMiniaturized
        }
        #endif
    }
}

extension EmptyScene: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] { [] }
}

extension TupleScene: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        Mirror(reflecting: value).children.flatMap { ($0.value as? any Scene)?._sceneEntries() ?? [] }
    }
}

extension WindowGroup: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .group, id: id, title: title?.plainString ?? "", valueType: valueType,
                     make: { value, environment in [makeNativeWindow(for: value, environment: environment)] })]
    }
}

extension Window: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .single, id: id, title: title.plainString, make: { _, environment in
            [WindowGroup(title, id: id) { content }.makeNativeWindow(for: nil, environment: environment)]
        })]
    }
}

extension UtilityWindow: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .utility, id: id, title: title.plainString, make: { _, environment in
            [UtilityWindow<_SceneContent<Content>>(title, id: id) {
                _SceneContent(content: content, environment: environment)
            }.makeUtilityPanel()]
        })]
    }
}

extension Settings: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .settings, title: "Settings", make: { _, environment in
            [Settings<_SceneContent<Content>> { _SceneContent(content: content, environment: environment) }
                .makeSettingsWindow()]
        })]
    }
}

extension _CommandsScene: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        #if os(macOS)
        let content = self.content
        _MainMenu.shared.add { content()._resolveCommands(into: &$0) }
        #endif
        return base._sceneEntries()
    }
}

extension _ConfiguredWindowScene: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        base._sceneEntries().map { entry in
            var entry = entry
            entry.configure.append(configure)
            return entry
        }
    }
}

/// A scene whose modifier changes the entries of another.
struct _EntryScene<Base: Scene>: Scene, _SceneInternal, _SceneEntryProviding {
    let base: Base
    let change: @MainActor (inout _SceneEntry) -> Void

    var body: Never { fatalError("_EntryScene is a primitive scene") }

    func _entries() -> [_SceneEntry] {
        base._sceneEntries().map { entry in
            var entry = entry
            change(&entry)
            return entry
        }
    }

    func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        _entries().flatMap { entry -> [AtomicKit.NSWindow] in
            if entry.kind == .settings {
                _SettingsWindowManager.shared.register { entry.makeWindows()[0] }
                return []
            }
            let windows = entry.makeWindows()
            windows.forEach { $0.makeKeyAndOrderFront(nil) }
            return windows
        }
    }
}
#endif

/// The content of a scene, with the environment its modifiers give it.
struct _SceneContent<Content: View>: View {
    let content: Content
    let environment: _SceneEnvironment

    var body: some View { content.transformEnvironment(\.self, transform: environment) }
}

/// The value a window is for, which its content can change.
@Observable final class _WindowValue<Value>: @unchecked Sendable {
    var value: Value
    init(_ value: Value) { self.value = value }
}

struct _WindowValueContent<Value, Content: View>: View {
    let value: _WindowValue<Value>
    let content: (Binding<Value>) -> Content

    var body: some View {
        // Reading it here makes the content again when it changes.
        _ = value.value
        return content(Binding(get: { value.value }, set: { value.value = $0 }))
    }
}

// MARK: - Actions

/// An action that opens a window (`SwiftUI.OpenWindowAction`).
@MainActor @preconcurrency public struct OpenWindowAction {
    /// Whether a window may become a tab of another (`SwiftUI.OpenWindowAction.SharingBehavior`). They never do here.
    public struct SharingBehavior: Hashable, Sendable {
        private let isRequired: Bool
        public static let requested = SharingBehavior(isRequired: false)
        public static let required = SharingBehavior(isRequired: true)
    }

    private let action: (@MainActor (String?, AnyHashable?) -> Void)?

    /// An action that does something else, as a preview or a test needs.
    @_spi(Host) public nonisolated init(action: @escaping @MainActor (String?, AnyHashable?) -> Void) { self.action = action }

    nonisolated init() { action = nil }

    private func open(_ id: String?, _ value: AnyHashable?) {
        if let action { return action(id, value) }
        #if os(macOS) || os(Windows)
        _SceneRegistry.shared.openWindow(id: id, value: value)
        #endif
    }

    public func callAsFunction(id: String) { open(id, nil) }
    public func callAsFunction<D: Codable & Hashable>(value: D) { open(nil, AnyHashable(value)) }
    public func callAsFunction<D: Codable & Hashable>(id: String, value: D) { open(id, AnyHashable(value)) }
    public func callAsFunction(id: String, sharingBehavior: SharingBehavior) { open(id, nil) }
    public func callAsFunction<D: Codable & Hashable>(value: D, sharingBehavior: SharingBehavior) { open(nil, AnyHashable(value)) }
    public func callAsFunction<D: Codable & Hashable>(id: String, value: D, sharingBehavior: SharingBehavior) {
        open(id, AnyHashable(value))
    }
}

/// An action that closes windows (`SwiftUI.DismissWindowAction`).
@MainActor @preconcurrency public struct DismissWindowAction {
    var window: _WindowReference?
    private let action: (@MainActor (String?, AnyHashable?) -> Void)?

    @_spi(Host) public nonisolated init(action: @escaping @MainActor (String?, AnyHashable?) -> Void) { self.action = action }

    nonisolated init(window: _WindowReference?) {
        action = nil
        self.window = window
    }

    private func close(_ id: String?, _ value: AnyHashable?) {
        if let action { return action(id, value) }
        #if os(macOS) || os(Windows)
        _SceneRegistry.shared.dismissWindow(id: id, value: value)
        #endif
    }

    /// Closes the window the view is in.
    public func callAsFunction() {
        if let action { return action(nil, nil) }
        #if os(macOS)
        window?.window?.close()
        #endif
    }
    public func callAsFunction(id: String) { close(id, nil) }
    public func callAsFunction<D: Codable & Hashable>(value: D) { close(nil, AnyHashable(value)) }
    public func callAsFunction<D: Codable & Hashable>(id: String, value: D) { close(id, AnyHashable(value)) }
}

/// An action that opens the settings of the app (`SwiftUI.OpenSettingsAction`).
@MainActor @preconcurrency public struct OpenSettingsAction {
    private let action: (@MainActor () -> Void)?

    @_spi(Host) public nonisolated init(action: @escaping @MainActor () -> Void) { self.action = action }

    nonisolated init() { action = nil }

    public func callAsFunction() {
        if let action { return action() }
        #if os(macOS) || os(Windows)
        _ = _SettingsWindowManager.shared.open()
        #endif
    }
}

/// The window a hosted view is in, for the actions of its environment.
final class _WindowReference: @unchecked Sendable {
    #if os(macOS)
    weak var window: AppKit.NSWindow?
    #endif
}

private struct WindowReferenceKey: EnvironmentKey { static var defaultValue: _WindowReference? { nil } }
private struct OpenWindowKey: EnvironmentKey { static var defaultValue: OpenWindowAction { OpenWindowAction() } }
private struct DismissWindowKey: EnvironmentKey { static var defaultValue: DismissWindowAction? { nil } }
private struct OpenSettingsKey: EnvironmentKey { static var defaultValue: OpenSettingsAction { OpenSettingsAction() } }

extension EnvironmentValues {
    var _windowReference: _WindowReference? {
        get { self[WindowReferenceKey.self] }
        set { self[WindowReferenceKey.self] = newValue }
    }

    /// Opens a window of the app (`SwiftUI.EnvironmentValues.openWindow`).
    public var openWindow: OpenWindowAction {
        get { self[OpenWindowKey.self] }
        @_spi(Host) set { self[OpenWindowKey.self] = newValue }
    }

    /// Closes a window of the app (`SwiftUI.EnvironmentValues.dismissWindow`).
    public var dismissWindow: DismissWindowAction {
        get { self[DismissWindowKey.self] ?? DismissWindowAction(window: _windowReference) }
        @_spi(Host) set { self[DismissWindowKey.self] = newValue }
    }

    /// Opens the settings of the app (`SwiftUI.EnvironmentValues.openSettings`).
    public var openSettings: OpenSettingsAction {
        get { self[OpenSettingsKey.self] }
        @_spi(Host) set { self[OpenSettingsKey.self] = newValue }
    }

    /// Whether the app can have several windows of a scene (`SwiftUI.EnvironmentValues.supportsMultipleWindows`).
    public var supportsMultipleWindows: Bool {
        #if os(macOS)
        true
        #else
        false
        #endif
    }
}
