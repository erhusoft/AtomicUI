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
    }

    private typealias Host = (view: NSHostingView<AnyView>, source: _MenuSource)

    let menu = NSMenu()
    private let appName: String
    private var commands: [(inout _CommandList) -> Void] = []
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
                hosts.append((NSHostingView(rootView: Self.hosted(content, source)), source))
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
        AnyView(VStack { content }._menuSource(source))
    }

    private static func shortcuts(in entries: [_MenuEntry]) -> [_KeyShortcut] {
        entries.flatMap { entry -> [_KeyShortcut] in
            switch entry {
            case let .action(_, _, shortcut): shortcut.map { [$0] } ?? []
            case let .submenu(_, children): shortcuts(in: children)
            case .disabled, .separator, .header: []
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
        let hasFormat = list.groups.contains { $0.placement == .textFormatting }
        let before: [Standard] = hasFormat ? [.app, .file, .edit, .format, .view] : [.app, .file, .edit, .view]
        let items = (before.compactMap { standard[$0] } + custom + [Standard.window, .help].compactMap { standard[$0] })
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
            items = menus.indices.contains(index) ? _nativeMenuItems(for: menus[index]) : []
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
            items += _nativeMenuItems(for: before)
            items += instead.isEmpty ? defaultItems(placement, taken: snapshot.shortcuts)
                : _nativeMenuItems(for: instead.flatMap(\.entries))
            items += _nativeMenuItems(for: after)
            items.append(.separator())
        }
        return items
    }

    /// Separators only between items: none first, none last, no two together.
    private static func withoutLooseSeparators(_ items: [NSMenuItem]) -> [NSMenuItem] {
        var result: [NSMenuItem] = []
        for item in items where !item.isSeparatorItem || result.last?.isSeparatorItem == false { result.append(item) }
        if result.last?.isSeparatorItem == true { result.removeLast() }
        return result
    }

    /// What a place of the menus has when the app does not replace it. A shortcut the commands have `taken` is theirs.
    private func defaultItems(_ placement: CommandGroupPlacement, taken: [_KeyShortcut]) -> [NSMenuItem] {
        func item(_ title: String, _ action: Selector?, _ key: String = "", _ modifiers: EventModifiers = .command) -> NSMenuItem {
            let isTaken = key.first.map { taken.contains(_KeyShortcut($0, modifiers: modifiers)) } ?? true
            let item = NSMenuItem(title: title, action: action, keyEquivalent: isTaken ? "" : key)
            if !isTaken {
                var flags: NSEvent.ModifierFlags = .command
                if modifiers.contains(.shift) { flags.insert(.shift) }
                if modifiers.contains(.option) { flags.insert(.option) }
                item.keyEquivalentModifierMask = flags
            }
            return item
        }
        switch placement {
        case .appInfo:
            return [item("About \(appName)", #selector(NSApplication.orderFrontStandardAboutPanel(_:)))]
        case .systemServices:
            let servicesItem = item("Services", nil)
            services.supermenu?.items.first { $0.submenu === services }?.submenu = nil
            servicesItem.submenu = services
            return [servicesItem]
        case .appVisibility:
            return [
                item("Hide \(appName)", #selector(NSApplication.hide(_:)), "h"),
                item("Hide Others", #selector(NSApplication.hideOtherApplications(_:)), "h", [.command, .option]),
                item("Show All", #selector(NSApplication.unhideAllApplications(_:))),
            ]
        case .appTermination:
            return [item("Quit \(appName)", #selector(NSApplication.terminate(_:)), "q")]
        case .saveItem:
            return [item("Close", #selector(NSWindow.performClose(_:)), "w")]
        case .undoRedo:
            return [
                item("Undo", #selector(_KeyboardInputView.undo(_:)), "z"),
                item("Redo", #selector(_KeyboardInputView.redo(_:)), "z", [.command, .shift]),
            ]
        case .pasteboard:
            return [
                item("Cut", #selector(NSText.cut(_:)), "x"),
                item("Copy", #selector(NSText.copy(_:)), "c"),
                item("Paste", #selector(NSText.paste(_:)), "v"),
                item("Delete", #selector(NSText.delete(_:))),
                item("Select All", #selector(NSResponder.selectAll(_:)), "a"),
            ]
        case .windowSize:
            return [
                item("Minimize", #selector(NSWindow.performMiniaturize(_:)), "m"),
                item("Zoom", #selector(NSWindow.performZoom(_:))),
            ]
        case .windowArrangement:
            return [item("Bring All to Front", #selector(NSApplication.arrangeInFront(_:)))]
        case .help:
            return [item("\(appName) Help", #selector(NSApplication.showHelp(_:)), "?")]
        default:
            return []
        }
    }
}
#endif
