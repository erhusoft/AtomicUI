import Foundation
#if os(Windows)
import Observation
#endif
import AtomicCore
import AtomicKit
#if os(macOS)
import AppKit
#endif

/// Tells the views of each window, and the app, in which phase they are (`SwiftUI.ScenePhase`).
///
/// As SwiftUI does on the Mac [O: small app with two windows]: a window is active while it is on the screen, inactive
/// while it is in the Dock and in the background while it is hidden. Which window or app is in front, or what covers it,
/// changes nothing. The app has the most active phase of its windows. The views of a window that closes are not told, but
/// the app is.
@MainActor @Observable final class _ScenePhases {
    static let shared = _ScenePhases()

    /// The phase of the app.
    private(set) var app = ScenePhase.background

    /// Makes the app hear its phase at once, before its windows hear theirs.
    @ObservationIgnored var tellApp: (@MainActor () -> Void)?

    #if os(macOS) || os(Windows)
    #if os(macOS)
    typealias _PhaseWindow = AppKit.NSWindow
    #else
    typealias _PhaseWindow = AtomicKit.NSWindow
    #endif
    @ObservationIgnored private var followed: [_FollowedWindow] = []

    /// Keeps the phase of what a window shows for as long as there is a window.
    func follow(_ window: _PhaseWindow, showing source: _SceneSource) {
        followed.append(_FollowedWindow(window, source: source))
        updateSoon()
    }

    @ObservationIgnored private var isWaiting = false

    /// Tells what changed once the windows are done changing: opening one can show and hide it.
    fileprivate func updateSoon() {
        guard !isWaiting else { return }
        isWaiting = true
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                self.isWaiting = false
                self.update()
            }
        }
    }

    /// Tells what changed: first the app, then the windows.
    private func update() {
        followed.removeAll { $0.window == nil }
        let phase = followed.compactMap(\.phase).max() ?? .background
        if app != phase {
            app = phase
            tellApp?()
        }
        for window in followed { window.tellViews() }
    }
    #endif
}

#if os(macOS)
@MainActor private final class _FollowedWindow: NSObject {
    private(set) weak var window: AppKit.NSWindow?
    private weak var source: _SceneSource?
    private var isClosing = false
    private var visibility: NSKeyValueObservation?

    init(_ window: AppKit.NSWindow, source: _SceneSource) {
        self.window = window
        self.source = source
        super.init()
        visibility = window.observe(\.isVisible) { [weak self] _, _ in
            MainActor.assumeIsolated { self?.changed() }
        }
        let center = NotificationCenter.default
        center.addObserver(self, selector: #selector(closes), name: AppKit.NSWindow.willCloseNotification, object: window)
        center.addObserver(self, selector: #selector(changed), name: AppKit.NSWindow.didMiniaturizeNotification, object: window)
        center.addObserver(self, selector: #selector(changed), name: AppKit.NSWindow.didDeminiaturizeNotification, object: window)
    }

    @objc private func closes() {
        isClosing = true
        // Its views go away with it, not when another window is opened.
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                if let window = self?.window, !window.isVisible { _SceneRegistry.shared.letGo(of: window) }
            }
        }
    }

    @objc private func changed() {
        if window?.isVisible == true { isClosing = false }
        _ScenePhases.shared.updateSoon()
    }

    var phase: ScenePhase? {
        guard let window else { return nil }
        return window.isMiniaturized ? .inactive : window.isVisible ? .active : .background
    }

    func tellViews() {
        guard !isClosing, let source, let phase, source.phase != phase else { return }
        source.phase = phase
    }
}
#elseif os(Windows)
@MainActor private final class _FollowedWindow {
    private(set) weak var window: AtomicKit.NSWindow?
    private weak var source: _SceneSource?
    private var isClosing = false
    private var observers: [any NSObjectProtocol] = []

    init(_ window: AtomicKit.NSWindow, source: _SceneSource) {
        self.window = window
        self.source = source
        let center = NotificationCenter.default
        observers.append(center.addObserver(forName: AtomicKit.NSWindow.willCloseNotification, object: window, queue: nil) { [weak self] _ in
            MainActor.assumeIsolated { self?.closes() }
        })
        for name in [AtomicKit.NSWindow.didMiniaturizeNotification, AtomicKit.NSWindow.didDeminiaturizeNotification, AtomicKit.NSWindow.didChangeVisibilityNotification] {
            observers.append(center.addObserver(forName: name, object: window, queue: nil) { [weak self] _ in
                MainActor.assumeIsolated { self?.changed() }
            })
        }
    }

    isolated deinit {
        for observer in observers { NotificationCenter.default.removeObserver(observer) }
    }

    private func closes() {
        isClosing = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated {
                if let window = self?.window, !window.isVisible { _SceneRegistry.shared.letGo(of: window) }
            }
        }
    }

    private func changed() {
        if window?.isVisible == true { isClosing = false }
        _ScenePhases.shared.updateSoon()
    }

    var phase: ScenePhase? {
        guard let window else { return nil }
        return window.isMiniaturized ? .inactive : window.isVisible ? .active : .background
    }

    func tellViews() {
        guard !isClosing, let source, let phase, source.phase != phase else { return }
        source.phase = phase
    }
}
#endif

/// Gives the views of a window its phase, without making them again when it changes.
struct _WindowPhase: _RemoveGlobalActorIsolation, ViewModifier {
    let source: _SceneSource

    func body(content: Content) -> some View { content.environment(\.scenePhase, source.phase) }
}

/// Gives an app its phase.
struct _AppPhase: _RemoveGlobalActorIsolation, ViewModifier {
    func body(content: Content) -> some View {
        content.environment(\.scenePhase, MainActor.assumeIsolated { _ScenePhases.shared.app })
    }
}
