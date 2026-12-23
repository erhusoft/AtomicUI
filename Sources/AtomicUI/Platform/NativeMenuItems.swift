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

/// The native items of a menu's entries, with their separators, headers, disabled items, submenus, shortcuts and what
/// they show beside their titles. Separators that separate nothing are left out, unless they are asked for; submenus
/// do as `inSubmenus` says.
@MainActor func _nativeMenuItems(for entries: [_MenuEntry], hidesLooseSeparators: Bool = true,
                                 inSubmenus: Bool? = nil) -> [NSMenuItem] {
    var items: [NSMenuItem] = []
    for entry in entries {
        if hidesLooseSeparators, case .separator = entry, items.last?.isSeparatorItem != false { continue }
        let item = nativeMenuItem(for: entry, inSubmenus ?? hidesLooseSeparators)
        if let keys = entry.details?.alternate, let first = items.last(where: { !$0.isAlternate }), !first.isSeparatorItem {
            // AppKit shows it in the place of the item before it, which has the same key, while its own are held.
            item.isAlternate = true
            item.keyEquivalent = first.keyEquivalent
            item.keyEquivalentModifierMask = first.keyEquivalent.isEmpty ? keys.nativeFlags
                : first.keyEquivalentModifierMask.union(keys.nativeFlags)
        }
        items.append(item)
    }
    if hidesLooseSeparators, items.last?.isSeparatorItem == true { items.removeLast() }
    return items
}

private extension _MenuEntry {
    var details: _MenuItemDetails? {
        switch self {
        case let .action(_, _, _, details), let .disabled(_, _, details), let .submenu(_, _, details): details
        case .separator, .header: nil
        }
    }
}

@MainActor private func nativeMenuItem(for entry: _MenuEntry, _ hidesLooseSeparators: Bool) -> NSMenuItem {
    switch entry {
    case let .action(title, action, shortcut, details):
        let target = MenuItemAction(action)
        let item = NSMenuItem(title: title, action: #selector(MenuItemAction.run(_:)), keyEquivalent: "")
        item.target = target
        item.representedObject = target
        item.show(shortcut)
        item.show(details)
        return item
    case let .disabled(title, shortcut, details):
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.show(shortcut)
        item.isEnabled = false
        item.show(details)
        return item
    case .separator:
        return .separator()
    case let .header(title):
        return .sectionHeader(title: title)
    case let .submenu(title, children, details):
        let item = NSMenuItem(title: title, action: nil, keyEquivalent: "")
        item.show(details)
        guard !children.isEmpty else { return item }
        let menu = NSMenu(title: title)
        menu.autoenablesItems = false
        menu.items = _nativeMenuItems(for: children, hidesLooseSeparators: hidesLooseSeparators)
        if details.isPalette { menu.presentationStyle = .palette }
        item.submenu = menu
        return item
    }
}

private extension NSMenuItem {
    func show(_ shortcut: _KeyShortcut?) {
        guard let shortcut else { return }
        keyEquivalent = String(shortcut.key)
        keyEquivalentModifierMask = shortcut.modifiers.nativeFlags
    }

    func show(_ details: _MenuItemDetails) {
        state = switch details.mark {
        case .on?: .on
        case .mixed?: .mixed
        case nil: .off
        }
        if #available(macOS 14.4, *) { subtitle = details.subtitle }
        toolTip = details.toolTip
        badge = switch details.badge {
        case let .count(count)?: NSMenuItemBadge(count: count)
        case let .text(text)?: NSMenuItemBadge(string: text)
        case nil: nil
        }
        image = details.image?.menuImage
        if let images = details.stateImages {
            onStateImage = images.on.menuImage
            offStateImage = images.off.menuImage
        }
    }
}

private extension DisplayListContent {
    var menuImage: NSImage? {
        switch self {
        // In the color of the text, as the items of the system.
        case let .symbol(name, _, _, _, _, _, _), let .image(name, _, true):
            return NSImage(systemSymbolName: name, accessibilityDescription: nil)
        case let .image(name, _, false): return NSImage(named: name)
        case let .encodedImage(data): return NSImage(data)
        default: return nil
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
