#if os(Windows)
import Foundation
import AtomicKit
@_spi(Host) import AtomicCore

/// The commands of an app on Windows: what `Scene.commands` and the scenes themselves add, read again each time a key
/// is pressed or a menu is shown, as `_MainMenu` does with the menu bar on the Mac. There is no bar here: the shortcuts
/// are dispatched from `NSHostingView.keyDown`, and the items go into the popups that show a menu of the app.
@MainActor final class _WindowsCommandRegistry {
    static let shared = _WindowsCommandRegistry()

    private typealias Host = (view: NSHostingView<AnyView>, source: _MenuSource)

    /// What the commands show, as it was read last.
    private struct Snapshot {
        var groups: [[_MenuEntry]] = []
        var menus: [[_MenuEntry]] = []
        var shortcuts: [_KeyShortcut] = []
    }

    /// The commands that the app adds itself, which are read again each time.
    private var commands: [(inout _CommandList) -> Void] = []
    /// The scenes of the app, which have commands and items of their own.
    var scenes: [_SceneEntry] = []
    private var groupHosts: [Host] = []
    private var menuHosts: [Host] = []
    private var snapshot: Snapshot?

    private init() {}

    /// Adds the commands of the app, which are read again each time.
    func add(_ resolve: @escaping (inout _CommandList) -> Void) {
        commands.append(resolve)
        snapshot = nil
    }

    private func resolve() -> _CommandList {
        var list = _CommandList()
        for command in commands { command(&list) }
        for scene in scenes { scene.commands.forEach { $0(&list) } }
        return list
    }

    /// What the commands show now. What is read serves the whole key or menu being handled.
    private func current() -> Snapshot {
        if let snapshot { return snapshot }
        let list = resolve()
        var result = Snapshot()
        result.groups = Self.read(list.groups.map(\.content), with: &groupHosts)
        result.menus = Self.read(list.menus.map(\.content), with: &menuHosts)
        result.shortcuts = (result.groups + result.menus).flatMap(Self.shortcuts(in:))
        snapshot = result
        DispatchQueue.main.async { [weak self] in self?.snapshot = nil }
        return result
    }

    private static func read(_ contents: [AnyView], with hosts: inout [Host]) -> [[_MenuEntry]] {
        if hosts.count > contents.count { hosts.removeLast(hosts.count - contents.count) }
        return contents.enumerated().map { index, content in
            if index == hosts.count {
                let source = _MenuSource()
                hosts.append((NSHostingView(unsized: Self.hosted(content, source)), source))
            } else {
                hosts[index].view.rootView = Self.hosted(content, hosts[index].source)
            }
            hosts[index].view.layout()
            Update.begin()
            defer { Update.end() }
            return hosts[index].source.entries()
        }
    }

    private static func hosted(_ content: AnyView, _ source: _MenuSource) -> AnyView {
        AnyView(_MenuLines { content }._menuSource(source))
    }

    private static func shortcuts(in entries: [_MenuEntry]) -> [_KeyShortcut] {
        entries.flatMap { entry -> [_KeyShortcut] in
            switch entry {
            case let .action(_, _, shortcut, _), let .disabled(_, shortcut, _): shortcut.map { [$0] } ?? []
            case let .submenu(_, children, _): shortcuts(in: children)
            case .separator, .header: []
            }
        }
    }

    // MARK: Dispatching shortcuts

    /// Runs the action of the command whose shortcut is this one, if there is one.
    @discardableResult func perform(_ shortcut: _KeyShortcut) -> Bool {
        let snapshot = current()
        guard snapshot.shortcuts.contains(shortcut),
              let action = Self.action(for: shortcut, in: snapshot.groups + snapshot.menus) else { return false }
        Update.begin()
        action()
        Update.end()
        return true
    }

    private static func action(for shortcut: _KeyShortcut, in groups: [[_MenuEntry]]) -> (() -> Void)? {
        for group in groups {
            if let action = action(for: shortcut, in: group) { return action }
        }
        return nil
    }

    private static func action(for shortcut: _KeyShortcut, in entries: [_MenuEntry]) -> (() -> Void)? {
        for entry in entries {
            switch entry {
            case let .action(_, action, found, _) where found == shortcut:
                return action
            case let .submenu(_, children, _):
                if let action = action(for: shortcut, in: children) { return action }
            default: break
            }
        }
        return nil
    }

    // MARK: The items that a popup shows

    /// The menus of the commands as items of a popup of Windows, each with its title.
    func commandMenus() -> [(title: String, items: [WindowsMenuItem])] {
        let list = resolve()
        let snapshot = current()
        return zip(list.menus, snapshot.menus).map { menu, entries in
            (title: menu.name, items: windowsMenuItems(for: entries))
        }
    }
}
#endif
