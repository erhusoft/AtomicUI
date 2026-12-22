#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

/// Runs the action of a menu item. The item keeps it, since a menu item does not retain its target.
@MainActor private final class MenuItemAction: NSObject {
    let action: () -> Void

    init(_ action: @escaping () -> Void) {
        self.action = action
    }

    @objc func run(_ sender: Any?) {
        Update.begin()
        action()
        Update.end()
    }
}

/// The native items of a menu's entries, with their separators, headers, disabled items, submenus and shortcuts.
@MainActor func _nativeMenuItems(for entries: [_MenuEntry]) -> [NSMenuItem] {
    entries.map { entry in
        switch entry {
        case let .action(title, action, shortcut):
            let target = MenuItemAction(action)
            let item = NSMenuItem(title: title, action: #selector(MenuItemAction.run(_:)), keyEquivalent: "")
            item.target = target
            item.representedObject = target
            if let shortcut {
                item.keyEquivalent = String(shortcut.key)
                item.keyEquivalentModifierMask = shortcut.modifiers.nativeFlags
            }
            return item
        case let .disabled(title):
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            item.isEnabled = false
            return item
        case .separator:
            return .separator()
        case let .header(title):
            return .sectionHeader(title: title)
        case let .submenu(title, children):
            let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
            let menu = NSMenu(title: title)
            menu.autoenablesItems = false
            menu.items = _nativeMenuItems(for: children)
            item.submenu = menu
            return item
        }
    }
}

private extension EventModifiers {
    var nativeFlags: NSEvent.ModifierFlags {
        var flags: NSEvent.ModifierFlags = []
        if contains(.command) { flags.insert(.command) }
        if contains(.shift) { flags.insert(.shift) }
        if contains(.option) { flags.insert(.option) }
        if contains(.control) { flags.insert(.control) }
        return flags
    }
}
#endif
