#if os(macOS)
import AppKit
import Observation
@_spi(Host) import AtomicCore

/// The menu bar of an app: the menus every Mac app has, with the groups and the menus of its `commands`.
///
/// The commands are views, so each group is hosted apart, unseen, and read as the items of a `Menu` are. A menu is made
/// again when AppKit asks for it: before it opens, and before it looks for a shortcut.
@MainActor final class _MainMenu: NSObject, NSMenuDelegate {
    static let shared = _MainMenu(appName: _MainMenu.nameOfApp)

    /// The menus an app has without asking, in the order of the menu bar.
    private enum Standard: CaseIterable {
        case app, file, edit, format, view, window, help

        var title: String {
            switch self {
            case .app: ""
            case .file: "File"
            case .edit: "Edit"
            case .format: "Format"
            case .view: "View"
            case .window: "Window"
            case .help: "Help"
            }
        }

        var placements: [CommandGroupPlacement] {
            switch self {
            case .app: [.appInfo, .appSettings, .systemServices, .appVisibility, .appTermination]
            case .file: [.newItem, .saveItem, .importExport, .printItem]
            case .edit: [.undoRedo, .pasteboard, .textEditing]
            case .format: [.textFormatting]
            case .view: [.toolbar, .sidebar]
            case .window: [.windowSize, .singleWindowList, .windowList, .windowArrangement]
            case .help: [.help]
            }
        }
    }

    /// A menu of the bar, and the items in it that are ours: AppKit adds others to some of them.
    private final class Entry {
        let item: NSMenuItem
        let menu: NSMenu
        var own: [NSMenuItem] = []

        @MainActor init(title: String, delegate: any NSMenuDelegate) {
            item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            menu = NSMenu(title: title)
            item.submenu = menu
            menu.delegate = delegate
        }
    }

    /// The items of all the commands, as they were read last.
    private struct Snapshot {
        var groups: [(group: _CommandList.Group, entries: [_MenuEntry])] = []
        var menus: [[_MenuEntry]] = []
        var shortcuts: [_KeyShortcut] = []
        var standard: Set<_StandardCommands> = []
        var hasFile = true
    }

    private typealias Host = (view: NSHostingView<AnyView>, source: _MenuSource)

    let menu = NSMenu()
    private let appName: String
    private var commands: [(inout _CommandList) -> Void] = []
    /// The scenes of the app, which have commands and items of their own.
    var scenes: [_SceneEntry] = [] { didSet { snapshot = nil } }
    private var standard: [Standard: Entry] = [:]
    private var custom: [Entry] = []
    private var groupHosts: [Host] = []
    private var menuHosts: [Host] = []
    private var snapshot: Snapshot?
    private var isObserving = false
    private let services = NSMenu(title: "Services")

    init(appName: String) {
        self.appName = appName
        super.init()
        for kind in Standard.allCases {
            standard[kind] = Entry(title: kind == .app ? appName : kind.title, delegate: self)
        }
    }

    private static var nameOfApp: String {
        let bundle = Bundle.main
        return bundle.object(forInfoDictionaryKey: "CFBundleDisplayName") as? String
            ?? bundle.object(forInfoDictionaryKey: "CFBundleName") as? String
            ?? ProcessInfo.processInfo.processName
    }

    /// Adds the commands of a scene, which are read again each time.
    func add(_ resolve: @escaping (inout _CommandList) -> Void) {
        commands.append(resolve)
        snapshot = nil
    }

    /// Makes this the menu bar of the running application.
    func install() {
        update()
        let app = NSApplication.shared
        app.mainMenu = menu
        app.servicesMenu = services
        app.windowsMenu = standard[.window]?.menu
        app.helpMenu = standard[.help]?.menu
    }

    /// Brings the whole bar up to date.
    func update() {
        snapshot = nil
        updateBar(resolve())
        for menu in menu.items.compactMap(\.submenu) { fill(menu) }
    }

    func menuNeedsUpdate(_ menu: NSMenu) {
        fill(menu)
    }

    // MARK: Reading the commands

    private func resolve() -> _CommandList {
        var list = _CommandList()
        for command in commands { command(&list) }
        for scene in scenes { scene.commands.forEach { $0(&list) } }
        return list
    }

    /// The items of the commands now. The menus of the bar are asked for one after another, so what is read serves them
    /// all until the event being handled is over.
    private func current() -> Snapshot {
        if let snapshot { return snapshot }
        let list = resolve()
        var result = Snapshot()
        let groups = Self.read(list.groups.map(\.content), with: &groupHosts)
        result.groups = Array(zip(list.groups, groups)).map { (group: $0.0, entries: $0.1) }
        result.menus = Self.read(list.menus.map(\.content), with: &menuHosts)
        result.standard = list.standard
        result.hasFile = hasFileMenu(list)
        result.shortcuts = (groups + result.menus).flatMap(Self.shortcuts)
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

    // MARK: Making the menus

    /// Puts in the bar the menus there are now, and does it again when something the commands read changes.
    private func updateBar(_ list: _CommandList) {
        let names = list.menus.map(\.name)
        if names != custom.map(\.menu.title) {
            custom = names.map { Entry(title: $0, delegate: self) }
        }
        func shown(_ kinds: [Standard]) -> [Entry] { kinds.filter { isShown($0, list) }.compactMap { standard[$0] } }
        let items = (shown([.app, .file, .edit, .format, .view]) + custom + shown([.window, .help]))
            .map(\.item)
        if items != menu.items {
            menu.removeAllItems()
            items.forEach(menu.addItem)
        }
        observe()
    }

    private func observe() {
        guard !isObserving else { return }
        isObserving = true
        withObservationTracking {
            _ = resolve()
        } onChange: { [weak self] in
            // What changes may change many times in a row, as while something moves.
            DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) {
                guard let self else { return }
                self.isObserving = false
                self.snapshot = nil
                self.updateBar(self.resolve())
            }
        }
    }

    private func fill(_ menu: NSMenu) {
        let entry: Entry
        let items: [NSMenuItem]
        if let (kind, found) = standard.first(where: { $0.value.menu === menu }) {
            entry = found
            items = standardItems(kind)
        } else if let index = custom.firstIndex(where: { $0.menu === menu }) {
            entry = custom[index]
            let menus = current().menus
            items = menus.indices.contains(index) ? Self.nativeItems(menus[index]) : []
        } else {
            return
        }
        for item in entry.own where item.menu === menu { menu.removeItem(item) }
        entry.own = Self.withoutLooseSeparators(items)
        for (index, item) in entry.own.enumerated() { menu.insertItem(item, at: index) }
    }

    private func standardItems(_ kind: Standard) -> [NSMenuItem] {
        let snapshot = current()
        var items: [NSMenuItem] = []
        for placement in kind.placements {
            let groups = snapshot.groups.filter { $0.group.placement == placement }
            let before = groups.filter { $0.group.goesBefore }.flatMap(\.entries)
            let instead = groups.filter { $0.group.isReplacement }
            let after = groups.filter { !$0.group.isReplacement && !$0.group.goesBefore }.flatMap(\.entries)
            items += Self.nativeItems(before)
            items += instead.isEmpty ? defaultItems(placement, snapshot)
                : Self.nativeItems(instead.flatMap(\.entries))
            items += Self.nativeItems(after)
            items.append(.separator())
        }
        return items
    }

    /// The items of some of the entries of a menu, with the separators at their ends, which others may follow.
    private static func nativeItems(_ entries: [_MenuEntry]) -> [NSMenuItem] {
        _nativeMenuItems(for: entries, hidesLooseSeparators: false, inSubmenus: true)
    }

    /// Separators only between items: none first, none last, no two together.
    private static func withoutLooseSeparators(_ items: [NSMenuItem]) -> [NSMenuItem] {
        var result: [NSMenuItem] = []
        for item in items where !item.isSeparatorItem || result.last?.isSeparatorItem == false { result.append(item) }
        if result.last?.isSeparatorItem == true { result.removeLast() }
        return result
    }

    // MARK: What the menus have without asking

    /// Whether the first scene still has the commands that every app does.
    private var hasDefaults: Bool { scenes.first { $0.kind != .menuBarExtra }?.hasDefaultCommands ?? true }

    private var hasDocuments: Bool { hasDefaults && scenes.contains { $0.kind == .document } }

    /// An app whose scenes open no windows of their own nor documents has no File menu, unless a command goes there.
    private func hasFileMenu(_ list: _CommandList) -> Bool {
        scenes.allSatisfy { $0.kind == .menuBarExtra || $0.kind == .other } || hasDocuments || !newWindowScenes.isEmpty
            || list.standard.contains(.importFromDevices)
            || list.groups.contains { Standard.file.placements.contains($0.placement) }
    }

    /// The scenes that open another window from the menu, with their place.
    private var newWindowScenes: [(offset: Int, element: _SceneEntry)] {
        scenes.enumerated().filter { $0.element.kind == .group && $0.element.valueType == nil && $0.element.hasDefaultCommands }
    }

    /// Whether a menu is in the bar.
    private func isShown(_ kind: Standard, _ list: _CommandList) -> Bool {
        let isUsed = list.groups.contains { kind.placements.contains($0.placement) }
        switch kind {
        case .file: return hasFileMenu(list) && (hasDefaults || isUsed || !newWindowScenes.isEmpty)
        case .format: return isUsed || list.standard.contains(.textFormatting)
        case .view: return true
        case .app: return hasDefaults || isUsed || !sceneEntries(.appSettings).isEmpty
        case .edit, .window, .help: return hasDefaults || isUsed || kind == .window && !sceneEntries(.singleWindowList).isEmpty
        }
    }

    /// The items that the scenes of the app put in a place of the menus.
    private func sceneEntries(_ placement: CommandGroupPlacement) -> [_MenuEntry] {
        let registry = _SceneRegistry.shared
        func keys(_ entry: _SceneEntry) -> _KeyShortcut? {
            entry.shortcut.map { _KeyShortcut($0.key.character, modifiers: $0.modifiers) }
        }
        switch placement {
        case .appSettings:
            guard scenes.contains(where: { $0.kind == .settings && $0.hasDefaultCommands }) else { return [] }
            return [.action(title: "Settings…", action: { _SettingsWindowManager.shared.open() },
                            shortcut: _KeyShortcut(",", modifiers: .command))]
        case .newItem:
            let groups = newWindowScenes
            let entries = groups.enumerated().map { index, group -> _MenuEntry in
                let name = group.element.title.isEmpty ? "New Window" : "New \(group.element.title) Window"
                let usual = index == 0 && !hasDocuments ? _KeyShortcut("n", modifiers: .command) : nil
                return .action(title: name, action: { registry.openWindow(at: group.offset) }, shortcut: keys(group.element) ?? usual)
            }
            return entries.count > 1 ? [.submenu(title: "New", entries: entries)] : entries
        case .sidebar:
            return scenes.enumerated().filter { $0.element.kind == .utility && $0.element.hasDefaultCommands }.map { index, entry in
                .action(title: "\(registry.isOpen(index) ? "Hide" : "Show") \(entry.title)",
                        action: { registry.toggleWindow(index) }, shortcut: keys(entry))
            }
        case .singleWindowList:
            // The window of an app that has only that one is always open.
            return scenes.enumerated().filter {
                $0.element.kind == .single && $0.element.hasDefaultCommands && $0.offset > 0
            }.map { index, entry in
                .action(title: entry.title, action: { registry.openWindow(at: index) }, shortcut: keys(entry))
            }
        default:
            return []
        }
    }

    /// The items that show or hide a column of the window with the keyboard.
    private func paneEntries(_ commands: Set<_StandardCommands>) -> [_MenuEntry] {
        let window = _WindowReference.key
        func entry(_ name: String, _ pane: _WindowPane?, _ key: Character) -> _MenuEntry {
            let shortcut = _KeyShortcut(key, modifiers: [.command, .control])
            guard let pane else { return .disabled(title: "Show \(name)", shortcut: shortcut) }
            return .action(title: "\(pane.isShown ? "Hide" : "Show") \(name)", action: pane.toggle, shortcut: shortcut)
        }
        return (commands.contains(.sidebar) ? [entry("Sidebar", window?.sidebar, "s")] : [])
            + (commands.contains(.inspector) ? [entry("Inspector", window?.inspector, "i")] : [])
    }

    /// What a place of the menus has when the app does not replace it. A shortcut the commands have `taken` is theirs.
    private func defaultItems(_ placement: CommandGroupPlacement, _ snapshot: Snapshot) -> [NSMenuItem] {
        let taken = snapshot.shortcuts
        func isTaken(_ key: String, _ flags: NSEvent.ModifierFlags) -> Bool {
            guard let key = key.first else { return false }
            var modifiers: EventModifiers = []
            if flags.contains(.command) { modifiers.insert(.command) }
            if flags.contains(.shift) { modifiers.insert(.shift) }
            if flags.contains(.option) { modifiers.insert(.option) }
            if flags.contains(.control) { modifiers.insert(.control) }
            return taken.contains(_KeyShortcut(key, modifiers: modifiers))
        }
        let own = Self.nativeItems(sceneEntries(placement).map { Self.without(taken, in: $0) })
        guard hasDefaults else { return own }
        if placement == .systemServices {
            let item = NSMenuItem(title: "Services", action: nil, keyEquivalent: "")
            services.supermenu?.items.first { $0.submenu === services }?.submenu = nil
            item.submenu = services
            return [item]
        }
        let standard = _StandardItem.items(placement, appName: appName, commands: snapshot.standard,
                                           hasFile: snapshot.hasFile, hasDocuments: hasDocuments)
        return standard.map { $0.native(isTaken: isTaken) }
            + (placement == .sidebar ? Self.nativeItems(paneEntries(snapshot.standard)) : []) + own
    }

    /// An entry that leaves the shortcuts the app uses.
    private static func without(_ taken: [_KeyShortcut], in entry: _MenuEntry) -> _MenuEntry {
        switch entry {
        case let .action(title, action, shortcut?, details) where taken.contains(shortcut):
            .action(title: title, action: action, details: details)
        case let .disabled(title, shortcut?, details) where taken.contains(shortcut): .disabled(title: title, details: details)
        case let .submenu(title, entries, details):
            .submenu(title: title, entries: entries.map { without(taken, in: $0) }, details: details)
        default: entry
        }
    }
}
#endif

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
