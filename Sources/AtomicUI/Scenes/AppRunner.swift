#if os(Windows)
import Foundation
#endif
import AtomicCore
import AtomicKit

#if os(macOS) || os(Windows)
/// Reads the scenes of an app, and reads them again when the state of the app changes.
///
/// The app is kept in a view that is never seen, so that its `@State`, `@StateObject`, `@AppStorage` and `@Environment`
/// have a storage, and what its body reads is followed.
@MainActor final class _AppRunner<A: App> {
    private var hosting: NSHostingView<ModifiedContent<_AppContent<A>, _AppPhase>>?
    private var read: [_SceneEntry] = []
    private var following: [Any] = []
    private var isRunning = false
    private var isWaiting = false
    private var newest: [_SceneChange] = []

    init(_ app: A) {
        let hosting = NSHostingView(unsized: _AppContent(app: app) { [weak self] entries, changes in
            self?.take(entries, changes)
        }.modifier(_AppPhase()))
        self.hosting = hosting
        readScenes()
    }

    /// Reads the body of the app, when something it reads changed.
    private func readScenes() {
        _ = hosting?.calculateFittingSize(proposal: ProposedLayoutSize(width: 1, height: 1))
    }

    /// The scenes as they are now.
    var entries: [_SceneEntry] { read }

    /// Opens the windows shown at launch. From then on the windows and the menus follow the app.
    @discardableResult
    func launch(in registry: _SceneRegistry = .shared) -> [AtomicKit.NSWindow] {
        self.registry = registry
        isRunning = true
        compareChanges()
        #if os(macOS) || os(Windows)
        if registry === _SceneRegistry.shared {
            _ScenePhases.shared.tellApp = { [weak self] in
                self?.readScenes()
                self?.compareChanges()
            }
        }
        #endif
        let windows = registry.launch(read)
        #if os(macOS)
        if registry === _SceneRegistry.shared { _MainMenu.shared.scenes = read }
        #elseif os(Windows)
        if registry === _SceneRegistry.shared { _WindowsCommandRegistry.shared.scenes = read }
        #endif
        return windows
    }

    private weak var registry: _SceneRegistry?

    private func take(_ entries: [_SceneEntry], _ changes: [_SceneChange]) {
        read = entries
        newest = changes
        guard isRunning, !isWaiting else { return }
        // The windows are changed once the graph that is telling it is done.
        isWaiting = true
        DispatchQueue.main.async { [weak self] in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    /// Shows what was read last.
    func update() {
        isWaiting = false
        guard let registry else { return }
        registry.update(read)
        #if os(macOS)
        if registry === _SceneRegistry.shared {
            _MainMenu.shared.scenes = read
            _MainMenu.shared.update()
        }
        #elseif os(Windows)
        if registry === _SceneRegistry.shared { _WindowsCommandRegistry.shared.scenes = read }
        #endif
        compareChanges()
    }

    private func compareChanges() {
        let changes = newest, before = following
        following = changes.map(\.value)
        for (index, change) in changes.enumerated() {
            if index < before.count { change.compare(before[index]) } else if change.runsAtStart { change.compare(nil) }
        }
    }
}

struct _AppContent<A: App>: _RemoveGlobalActorIsolation, View {
    let app: A
    let take: @MainActor ([_SceneEntry], [_SceneChange]) -> Void

    var body: some View {
        _SceneRegistry.shared.changes = []
        // The commands are read here, where what they need is followed and their own types keep their state.
        let entries = app.body._sceneEntries().map { entry in
            var entry = entry
            var list = _CommandList()
            entry.commands.forEach { $0(&list) }
            entry.commands = [{ [list] in $0.append(list) }]
            return entry
        }
        let changes = _SceneRegistry.shared.changes
        _SceneRegistry.shared.changes = []
        take(entries, changes)
        return Color.clear
    }
}
#endif
