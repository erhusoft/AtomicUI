import Foundation
@_spi(Host) import AtomicCore
import AtomicKit
import Observation
import Combine
#if os(macOS)
import class AppKit.NSApplication
import class AppKit.NSScreen
import class AppKit.NSWindow
#endif

/// Changes to the environment of the views of a scene.
typealias _SceneEnvironment = (inout EnvironmentValues) -> Void

#if os(macOS) || os(Windows)
/// One scene of an app: how to make its windows, and what its modifiers say of them.
@MainActor struct _SceneEntry {
    enum Kind { case group, single, utility, settings, document, menuBarExtra, other }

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
    /// Where its windows first go, and where they go when they are zoomed.
    var placement: (@MainActor (WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement)?
    var idealPlacement: (@MainActor (WindowLayoutRoot, WindowPlacementContext) -> WindowPlacement)?
    /// The events from outside the app that it takes, or `nil` for all of them.
    var externalEvents: Set<String>?
    /// The commands its modifiers add, and whether it has the ones that every scene does.
    var commands: [@MainActor (inout _CommandList) -> Void] = []
    var hasDefaultCommands = true
    /// Keeps the value a window is for, so that its content can change it.
    var box: @MainActor (Any?) -> Any? = { $0 }
    /// What its windows show for a value.
    var content: (@MainActor (Any?) -> AnyView)?
    /// Makes a window that shows a view.
    var window: (@MainActor (AnyView) -> AtomicKit.NSWindow)?
    /// Does what a scene without windows of its own does, and again with what it says now.
    var run: (@MainActor (_SceneEntry) -> [AtomicKit.NSWindow])?
    var follow: (@MainActor (_SceneEntry, _ index: Int) -> Void)?

    /// Changes the environment of its views as its modifiers say.
    var changesToEnvironment: _SceneEnvironment {
        let environment = environment
        return { values in environment.forEach { $0(&values) } }
    }

    static func matches(_ event: String, _ conditions: Set<String>) -> Bool {
        conditions.contains { $0 == "*" || !$0.isEmpty && event.contains($0) }
    }

    func takes(event: String) -> Bool { externalEvents.map { Self.matches(event, $0) } ?? true }

    /// A window with all that the modifiers say, not yet on the screen, and what it shows.
    func makeWindow(for value: Any? = nil) -> (window: AtomicKit.NSWindow, source: _SceneSource)? {
        guard let content, let window else { return nil }
        let source = _SceneSource(content: content(value), environment: changesToEnvironment)
        let made = window(AnyView(_SceneRoot(source: source)))
        configure.forEach { $0(made) }
        #if os(macOS)
        _ScenePhases.shared.follow(made.ensureNativeAppKitWindow(), showing: source)
        #elseif os(Windows)
        _ScenePhases.shared.follow(made, showing: source)
        #endif
        return (made, source)
    }

    func makeWindows(for value: Any? = nil) -> [AtomicKit.NSWindow] {
        if let run {
            let windows = run(self)
            for window in windows { configure.forEach { $0(window) } }
            return windows
        }
        return makeWindow(for: box(value)).map { [$0.window] } ?? []
    }
}

/// What a window shows, which changes when the app says something else of its scene.
@Observable final class _SceneSource: @unchecked Sendable {
    var content: AnyView
    @ObservationIgnored var environment: _SceneEnvironment
    /// The phase of the window.
    var phase = ScenePhase.background

    init(content: AnyView, environment: @escaping _SceneEnvironment) {
        self.content = content
        self.environment = environment
    }
}

struct _SceneRoot: _RemoveGlobalActorIsolation, View {
    let source: _SceneSource

    var body: some View {
        let content = source.content
        _SceneContent(content: content, environment: source.environment)
            .modifier(_WindowPhase(source: source))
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
            return [_SceneEntry(kind: .other, title: "", run: { _ in primitive._makeAndPresentNativeWindows() })]
        }
        return Body.self == Never.self ? [] : _connected(self).body._sceneEntries()
    }
}

/// The scenes of the running app and the windows each has open: what `openWindow` and `dismissWindow` act on.
@MainActor final class _SceneRegistry {
    static let shared = _SceneRegistry()

    private struct Open {
        var entry: Int
        let value: AnyHashable?
        /// What holds the value for the content.
        let box: Any?
        let window: AtomicKit.NSWindow
        let source: _SceneSource?
    }

    private(set) var entries: [_SceneEntry] = []
    /// The values that the scenes being read follow.
    var changes: [_SceneChange] = []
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
            case .other, .document, .menuBarExtra:
                opened += entry.makeWindows()
            case .settings:
                registerSettings(entry)
            case .group, .single, .utility:
                let isShown = entry.launch == .automatic ? index == first : entry.launch == .presented
                if isShown { opened += open(index, value: nil) }
            }
        }
        return opened
    }

    private func registerSettings(_ entry: _SceneEntry) {
        _SettingsWindowManager.shared.register { [weak self] in
            guard let self, let made = (entries.first { $0.kind == .settings } ?? entry).makeWindow() else {
                return entry.makeWindows()[0]
            }
            settings = made.source
            return made.window
        }
    }

    private var settings: _SceneSource?

    /// Takes what the app says of its scenes now. The windows that are open show it, and those of a scene that is no
    /// longer there are closed.
    func update(_ scenes: [_SceneEntry]) {
        // A scene is known by its kind, its identifier and its place among the ones like it.
        func names(_ entries: [_SceneEntry]) -> [String] {
            var seen: [String: Int] = [:]
            return entries.map { entry in
                let name = "\(entry.kind) \(entry.id ?? "") \(entry.valueType.map { "\($0)" } ?? "")"
                seen[name, default: 0] += 1
                return "\(name) \(seen[name]!)"
            }
        }
        forgetClosed()
        let before = names(entries), now = names(scenes)
        entries = scenes
        var closing: [AtomicKit.NSWindow] = []
        windows = windows.compactMap { open in
            guard let index = now.firstIndex(of: before[open.entry]) else {
                closing.append(open.window)
                return nil
            }
            var open = open
            // A window that is open keeps the title it was made with; its views change it with `navigationTitle`.
            open.entry = index
            show(scenes[index], in: open.source, box: open.box)
            return open
        }
        closing.forEach { $0.close() }
        for (index, entry) in scenes.enumerated() {
            if entry.kind == .settings { show(entry, in: settings, box: nil) }
            if entry.kind == .settings, !before.contains(now[index]) { registerSettings(entry) }
            let place = scenes[..<index].count { $0.kind == entry.kind }
            entry.follow?(entry, place)
        }
    }

    private func show(_ entry: _SceneEntry, in source: _SceneSource?, box: Any?) {
        guard let source, let content = entry.content else { return }
        source.environment = entry.changesToEnvironment
        source.content = content(box)
    }

    /// Whether a window of a scene is on the screen.
    func isOpen(_ index: Int) -> Bool {
        forgetClosed()
        return windows.contains { $0.entry == index }
    }

    #if os(macOS)
    /// Told when a window may have been opened or closed.
    static var changes: AnyPublisher<Void, Never> {
        let center = NotificationCenter.default
        return center.publisher(for: AppKit.NSWindow.didBecomeKeyNotification)
            .merge(with: center.publisher(for: AppKit.NSWindow.didChangeOcclusionStateNotification),
                   center.publisher(for: AppKit.NSWindow.willCloseNotification))
            .receive(on: DispatchQueue.main)
            .map { _ in }
            .eraseToAnyPublisher()
    }
    #endif

    /// The command that shows or hides the windows of the scene with a name: its title and what it does.
    func toggle(forID id: String) -> (title: String, action: @MainActor () -> Void)? {
        guard let index = entries.firstIndex(where: { $0.id == id && [.group, .single, .utility].contains($0.kind) }) else { return nil }
        let title = entries[index].title
        // A group opens another one each time.
        if entries[index].kind == .group { return ("Show \(title)", { self.open(index, value: nil) }) }
        return (isOpen(index) ? "Hide \(title)" : "Show \(title)", { self.toggleWindow(index) })
    }

    func toggleWindow(_ index: Int) {
        guard isOpen(index) else {
            open(index, value: nil)
            return
        }
        for open in windows where open.entry == index { open.window.close() }
        forgetClosed()
    }

    /// Opens a window of the first scene that has some.
    func reopen() {
        if let index = entries.firstIndex(where: { $0.kind == .group && $0.valueType == nil || $0.kind == .single }) {
            open(index, value: nil)
        }
    }

    /// Whether closing the last document window should end the app by default.
    var endsWithItsWindow: Bool {
        #if os(Windows)
        // Without a menu bar extra, there is no persistent entry point after closing the windows.
        return !entries.contains { $0.kind == .menuBarExtra }
        #else
        return entries.first { $0.kind != .menuBarExtra }?.kind == .single
        #endif
    }

    func openWindow(at index: Int) { open(index, value: nil) }

    /// Shows a window to take an event from outside the app when no open one can: `true` when there is one.
    ///
    /// First come the windows whose views would rather take it, then those that let it in, and then a new one of a scene
    /// that takes it.
    @discardableResult
    func prepare(forEvent name: String) -> Bool {
        if let open = open(forEvent: name) {
            open.window.makeKeyAndOrderFront(nil)
            return true
        }
        guard let index = entries.firstIndex(where: {
            ($0.kind == .group && $0.valueType == nil || $0.kind == .single) && $0.takes(event: name)
        }) else { return false }
        open(index, value: nil)
        return true
    }

    /// The open window that takes an event, by the place of its scene.
    func window(forEvent name: String) -> Int? { open(forEvent: name)?.entry }

    private func open(forEvent name: String) -> Open? {
        forgetClosed()
        func wishes(_ open: Open) -> _ExternalEvents? {
            #if os(macOS)
            (open.window.nativeAppKitWindow?.contentView as? any _ExternalEventsReading)?.externalEvents
            #else
            nil
            #endif
        }
        // The one in use before the others.
        var candidates = windows
        #if os(macOS)
        if let key = candidates.firstIndex(where: { $0.window.nativeAppKitWindow?.isKeyWindow == true }) {
            candidates.insert(candidates.remove(at: key), at: 0)
        }
        #endif
        return candidates.first { wishes($0).map { _SceneEntry.matches(name, $0.preferring) } ?? false }
            ?? candidates.first { open in
                wishes(open).map { _SceneEntry.matches(name, $0.allowing) } ?? entries[open.entry].takes(event: name)
            }
    }

    #if os(macOS)
    /// The window of a scene that is open.
    func nativeWindow(_ index: Int) -> AppKit.NSWindow? { windows.first { $0.entry == index }?.window.nativeAppKitWindow }
    #endif

    func openWindow(id: String?, value: AnyHashable?, styles: OpenWindowAction.Styles = .init()) {
        let type = value.map { Swift.type(of: $0.base) as Any.Type }
        let index = entries.firstIndex { entry in
            if let id, entry.id != id { return false }
            guard [.group, .single, .utility].contains(entry.kind) else { return false }
            guard let type else { return true }
            return entry.valueType.map { $0 == type } ?? false
        }
        guard let index else { return }
        open(index, value: value) { window in
            if let style = styles.window { _WindowStyling.apply(style, to: window) }
            if let style = styles.toolbar { _WindowStyling.apply(style, to: window) }
        }
    }

    @discardableResult
    private func open(_ index: Int, value: AnyHashable?,
                      configure: (AtomicKit.NSWindow) -> Void = { _ in }) -> [AtomicKit.NSWindow] {
        forgetClosed()
        let entry = entries[index]
        // A group opens another window each time, but one only for each value.
        if entry.kind != .group || value != nil,
           let existing = windows.first(where: { $0.entry == index && $0.value == value }) {
            existing.window.makeKeyAndOrderFront(nil)
            return [existing.window]
        }
        let box = entry.box(value?.base)
        guard let made = entry.makeWindow(for: box) else { return [] }
        let window = made.window
        window.isReleasedWhenClosed = false
        configure(window)
        place(window, at: entry.position)
        #if os(macOS)
        if let native = window.nativeAppKitWindow {
            if let placement = entry.placement { _WindowPlacing.place(native, as: placement) }
            if let ideal = entry.idealPlacement { _WindowPlacing.zoom(native, to: ideal) }
        }
        #elseif os(Windows)
        if let placement = entry.placement { _WindowPlacing.place(window, as: placement) }
        #endif
        window.makeKeyAndOrderFront(nil)
        windows.append(Open(entry: index, value: value, box: box, window: window, source: made.source))
        return [window]
    }

    private func place(_ window: AtomicKit.NSWindow, at position: UnitPoint?) {
        #if os(macOS)
        guard let native = window.nativeAppKitWindow, let screen = native.screen ?? AppKit.NSScreen.main else {
            return window.center()
        }
        let isFirst = windows.last?.window.nativeAppKitWindow?.isVisible != true
        // The first window goes in the middle, without AppKit's rise above it.
        if let position = position ?? (isFirst ? .center : nil) {
            let area = screen.visibleFrame, size = native.frame.size
            native.setFrameOrigin(NSPoint(x: area.minX + (area.width - size.width) * position.x,
                                          y: area.minY + (area.height - size.height) * (1 - position.y)))
        } else if let last = windows.last?.window.nativeAppKitWindow {
            // Each window a little below the last one, as AppKit's are.
            native.setFrameTopLeftPoint(last.cascadeTopLeft(from: NSPoint(x: last.frame.minX, y: last.frame.maxY)))
        }
        #elseif os(Windows)
        let area = window.screenMetrics.visible, size = window.frame.size
        let isFirst = windows.last?.window.isVisible != true
        if let position = position ?? (isFirst ? .center : nil) {
            let x = area.minX + (area.width - size.width) * position.x
            let y = area.minY + (area.height - size.height) * position.y
            window.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: false)
        } else if let last = windows.last?.window {
            let prev = last.screenFrame
            let x = min(prev.minX + 26, max(area.minX, area.maxX - size.width))
            let y = min(prev.minY + 26, max(area.minY, area.maxY - size.height))
            window.setFrame(NSRect(x: x, y: y, width: size.width, height: size.height), display: false)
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

    #if os(macOS)
    /// Lets go of a window that was closed and of what it shows, whose views go away.
    func letGo(of window: AppKit.NSWindow) {
        guard let index = windows.firstIndex(where: { $0.window.nativeAppKitWindow === window }) else { return }
        windows.remove(at: index)
        window.contentView = nil
    }
    #elseif os(Windows)
    /// Lets go of a window that was closed and of what it shows, whose views go away.
    func letGo(of window: AtomicKit.NSWindow) {
        guard let index = windows.firstIndex(where: { $0.window === window }) else { return }
        windows.remove(at: index)
        window.contentView = nil
    }
    #endif

    private func forgetClosed() {
        #if os(macOS)
        // The windows of a hidden app are not on the screen, but they are not closed.
        guard NSApp?.isHidden != true else { return }
        windows.removeAll { open in
            guard let native = open.window.nativeAppKitWindow else { return true }
            return !native.isVisible && !native.isMiniaturized
        }
        #elseif os(Windows)
        windows.removeAll { open in
            !open.window.isVisible && !open.window.isMiniaturized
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
                     box: { makeBox?($0) ?? $0 }, content: { AnyView(makeContent?($0) ?? content) },
                     window: { WindowGroup<AnyView>.makeNativeWindow(title: title, showing: $0) })]
    }
}

extension Window: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .single, id: id, title: title.plainString, content: { _ in AnyView(content) },
                     window: { WindowGroup<AnyView>.makeNativeWindow(title: title, showing: $0) })]
    }
}

extension UtilityWindow: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .utility, id: id, title: title.plainString, content: { _ in AnyView(content) },
                     window: { root in UtilityWindow<AnyView>(title, id: id) { root }.makeUtilityPanel() })]
    }
}

extension Settings: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        [_SceneEntry(kind: .settings, title: "Settings", content: { _ in AnyView(content) },
                     window: { root in Settings<AnyView> { root }.makeSettingsWindow() })]
    }
}

extension _CommandsScene: _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        let content = self.content
        var entries = base._sceneEntries()
        for index in entries.indices {
            // Without them, neither its own commands nor those every scene has are left.
            if removes {
                entries[index].commands = []
                entries[index].hasDefaultCommands = false
            }
        }
        if let content, !entries.isEmpty { entries[0].commands.append { content()._resolveCommands(into: &$0) } }
        return entries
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
struct _SceneContent<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: Content
    let environment: _SceneEnvironment

    var body: some View { content.transformEnvironment(\.self, transform: environment) }
}

/// The value a window is for, which its content can change.
@Observable final class _WindowValue<Value>: @unchecked Sendable {
    var value: Value
    init(_ value: Value) { self.value = value }
}

struct _WindowValueContent<Value, Content: View>: _RemoveGlobalActorIsolation, View {
    let value: _WindowValue<Value>
    let content: (Binding<Value>) -> Content

    var body: some View {
        // Reading it here makes the content again when it changes.
        _ = value.value
        return content(Binding(get: { value.value }, set: { value.value = $0 }))
    }
}

// MARK: - Events from outside

/// The events from outside the app that the views of a window would rather take, and those they let in.
struct _ExternalEvents: Equatable {
    var preferring: Set<String>
    var allowing: Set<String>
}

struct _ExternalEventsKey: PreferenceKey {
    static let defaultValue: _ExternalEvents? = nil

    static func reduce(value: inout _ExternalEvents?, nextValue: () -> _ExternalEvents?) {
        guard let next = nextValue() else { return }
        value = value.map {
            _ExternalEvents(preferring: $0.preferring.union(next.preferring), allowing: $0.allowing.union(next.allowing))
        } ?? next
    }
}

#if os(macOS)
/// A hosted view that knows which events its views take.
@MainActor protocol _ExternalEventsReading { var externalEvents: _ExternalEvents? { get } }
#endif

nonisolated extension View {
    /// The events from outside the app that this window would rather take, and those it lets in when no other does
    /// (`SwiftUI.View.handlesExternalEvents(preferring:allowing:)`).
    nonisolated public func handlesExternalEvents(preferring: Set<String>, allowing: Set<String>) -> some View {
        preference(key: _ExternalEventsKey.self, value: _ExternalEvents(preferring: preferring, allowing: allowing))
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

    /// The styles of the windows it opens, in place of those of their scenes.
    struct Styles {
        var window: (any WindowStyle)?
        var toolbar: (any WindowToolbarStyle)?
    }

    nonisolated(unsafe) var styles = Styles()

    private let action: (@MainActor (String?, AnyHashable?) -> Void)?

    /// An action that does something else, as a preview or a test needs.
    @_spi(Host) public nonisolated init(action: @escaping @MainActor (String?, AnyHashable?) -> Void) { self.action = action }

    nonisolated init() { action = nil }

    private func open(_ id: String?, _ value: AnyHashable?) {
        if let action { return action(id, value) }
        #if os(macOS) || os(Windows)
        _SceneRegistry.shared.openWindow(id: id, value: value, styles: styles)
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
    /// The columns of the window that a menu can show or hide.
    var sidebar: _WindowPane?
    var inspector: _WindowPane?

    @MainActor private static let all = NSHashTable<_WindowReference>.weakObjects()

    @MainActor init() { Self.all.add(self) }

    /// That of the window with the keyboard.
    @MainActor static var key: _WindowReference? {
        let app = AppKit.NSApplication.shared
        guard let window = app.keyWindow ?? app.mainWindow else { return nil }
        // Views inside others have a reference too: the one that knows of columns.
        let found = all.allObjects.filter { $0.window === window }
        return found.first { $0.sidebar != nil || $0.inspector != nil } ?? found.first
    }
    #endif
}

/// A column of a window that can be shown or hidden.
struct _WindowPane {
    var isShown: Bool
    var toggle: () -> Void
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
        #if os(macOS) || os(Windows)
        true
        #else
        false
        #endif
    }
}
