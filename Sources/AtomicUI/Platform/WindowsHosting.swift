#if os(Windows)
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicRender
import Foundation

/// Measures text the way `WindowsRenderer` draws it: what `AppKitTextMeasurer` does on the Mac.
struct WindowsTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room, size = WindowsTextMeasures.of(text.renderText).measure(width: room.width, height: room.height)
        return LayoutSize(width: size.width, height: size.height)
    }

    func spacing(of text: Text) -> TextSpacing? {
        let text = text.renderText
        guard !text.string.isEmpty else { return TextSpacing(above: 0, below: 0) }
        let spacing = WindowsTextMeasures.of(text).spacing
        return TextSpacing(above: spacing.above, below: spacing.below, leading: spacing.leading)
    }

    func capHeight(of font: Font?) -> Double? { WindowsTextMeasures.capHeight(of: Text(verbatim: "").font(font).renderText) }

    func fieldLineHeight(of font: Font?, isIdeal: Bool) -> Double? {
        WindowsTextMeasures.fieldLineHeight(of: Text(verbatim: "").font(font).renderText, isIdeal: isIdeal)
    }

    func baselines(of text: Text, width: Double) -> (first: Double, last: Double)? {
        WindowsTextMeasures.of(text.renderText).measure(width: max(1, width)).baselines
    }

    func prepared(_ text: Text) -> (any PreparedText)? { WindowsPreparedText(text.renderText) }

    func lines(of text: RenderText, in size: LayoutSize) -> RenderTextLines { .of(text, width: size.width, height: size.height) }
}

private final class WindowsPreparedText: PreparedText {
    private let measures: WindowsTextMeasures
    let spacing: TextSpacing?

    init(_ text: RenderText) {
        measures = .of(text)
        let given = text.string.isEmpty ? (above: 0, below: 0, leading: 0) : measures.spacing
        spacing = TextSpacing(above: given.above, below: given.below, leading: given.leading)
    }

    func size(proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room, size = measures.measure(width: room.width, height: room.height)
        return LayoutSize(width: size.width, height: size.height)
    }

    func baselines(in size: LayoutSize) -> (first: Double, last: Double)? {
        measures.measure(width: max(0, size.width), height: size.height).baselines
    }
}

private extension ProposedLayoutSize {
    /// What limits a text: nothing does where there is no end of room.
    var room: (width: Double?, height: Double?) {
        (width.flatMap { $0.isFinite ? max(0, $0) : nil }, height.flatMap { $0.isFinite ? max(0, $0) : nil })
    }
}

/// Sizes images as `WindowsRenderer` draws them. An image that cannot be found takes no room.
struct WindowsImageProvider: PlatformImageProvider {
    func size(of image: Image.Storage, pointSize: Double) -> LayoutSize? { size(of: image, pointSize: pointSize, weight: nil) }

    func size(of image: Image.Storage, pointSize: Double, weight: Double?) -> LayoutSize? {
        switch image {
        case .named(let name, let bundle):
            let size = WindowsRenderer.pixelSize(of: .named(name, bundlePath: bundle))
            return LayoutSize(width: Double(size?.width ?? 0), height: Double(size?.height ?? 0))
        case .system(let name):
            return symbol(named: name, pointSize: pointSize, weight: weight ?? 400, imageScale: .medium, scale: 1)?.size ?? .zero
        case .loaded(let data):
            return LayoutSize(width: data.width, height: data.height)
        }
    }

    func spacing(pointSize: Double) -> TextSpacing? {
        let above = (pointSize * 0.1375).rounded()
        return TextSpacing(above: above, below: above + 1, isSymbol: true)
    }

    func symbol(named name: String, pointSize: Double, weight: Double, imageScale: Image.Scale, scale: Double) -> SymbolMetrics? {
        // The icons of Windows have one weight of their own: the metrics say of the scale, not of the weight, and
        // what draws them already takes the weight for the few that draw lines instead of an icon.
        guard let found = WindowsSymbols.metrics(named: name, pointSize: pointSize, scale: imageScale.drawn) else { return nil }
        let size = LayoutSize(width: found.width, height: found.height)
        return SymbolMetrics(size: size, baseline: found.baseline, ink: LayoutRect(x: 0, y: 0, width: size.width, height: size.height),
                             box: size, boxBaseline: found.baseline)
    }
}

extension NSEvent {
    var heldModifiers: EventModifiers { EventModifiers(modifierFlags) }

    /// The keys that the views know by a character of their own, as on the Mac.
    private static let special: [UInt16: Character] = [
        0x26: "\u{F700}", 0x28: "\u{F701}", 0x25: "\u{F702}", 0x27: "\u{F703}", 0x24: "\u{F729}", 0x23: "\u{F72B}", 0x21: "\u{F72C}", 0x22: "\u{F72D}",
        0x2E: "\u{F728}", 0x08: "\u{7F}", 0x0D: "\r", 0x09: "\t", 0x1B: "\u{1B}", 0x20: " ",
    ]

    func input(_ phase: _KeyInput.Phase) -> _KeyInput? {
        let typed = characters ?? ""
        var key = Self.special[keyCode]
        // With Control the character is a code: the keys of letters and digits are numbered as their characters.
        if key == nil, (0x30...0x5A).contains(keyCode) { key = Character(Unicode.Scalar(UInt8(keyCode))).lowercased().first }
        if key == nil { key = typed.lowercased().first }
        if (0x70...0x7B).contains(keyCode) { key = Unicode.Scalar(0xF704 + UInt32(keyCode) - 0x70).map(Character.init) }
        guard let key else { return nil }
        let isText = typed.unicodeScalars.allSatisfy { $0.value >= 0x20 && $0.value != 0x7F }
        return _KeyInput(key: key, characters: isText && !typed.isEmpty ? typed : String(key), modifiers: heldModifiers, phase: phase)
    }

    /// What the key asks of a text: the keys of Windows, with Control where the Mac has Option or Command.
    var edit: TextInputEvent? {
        let held = heldModifiers, isExtending = held.contains(.shift), byWords = held.contains(.command) || held.contains(.option)
        switch keyCode {
        case 0x25: return .move(byWords ? .wordLeft : .left, extending: isExtending)
        case 0x27: return .move(byWords ? .wordRight : .right, extending: isExtending)
        case 0x26: return .move(.up, extending: isExtending)
        case 0x28: return .move(.down, extending: isExtending)
        case 0x24: return .move(byWords ? .documentStart : .start, extending: isExtending)
        case 0x23: return .move(byWords ? .documentEnd : .end, extending: isExtending)
        case 0x08: return byWords ? .delete(.wordLeft) : .deleteBackward
        case 0x2E: return .delete(byWords ? .wordRight : .right)
        case 0x0D: return .submit
        case 0x09: return isExtending ? .focusPrevious : .focusNext
        default: break
        }
        guard !held.contains(.command), let characters, !characters.isEmpty,
              characters.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value != 0x7F }) else { return nil }
        return .insert(characters)
    }
}

extension EventModifiers {
    init(_ flags: NSEventModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.control) { insert(.control) }
    }
}

/// The items of a menu for `WindowsMenu`. Separators that separate nothing are left out.
@MainActor func windowsMenuItems(for entries: [_MenuEntry]) -> [WindowsMenuItem] {
    var items: [WindowsMenuItem] = []
    for entry in entries {
        var item: WindowsMenuItem
        switch entry {
        case let .action(title, action, shortcut, details):
            item = WindowsMenuItem(title: title) {
                Update.begin()
                action()
                Update.end()
            }
            item.subtitle = details.subtitle ?? ""
            item.keys = shortcut?.shown ?? ""
            item.mark = details.mark == .on ? .on : details.mark == .mixed ? .mixed : .none
        case let .disabled(title, shortcut, details):
            item = WindowsMenuItem(title: title)
            item.isEnabled = false
            item.subtitle = details.subtitle ?? ""
            item.keys = shortcut?.shown ?? ""
            item.mark = details.mark == .on ? .on : details.mark == .mixed ? .mixed : .none
        case .separator:
            if items.last.map({ $0.kind == .separator }) ?? true { continue }
            item = .separator
        case let .header(title):
            item = WindowsMenuItem(title: title)
            item.kind = .header
        case let .submenu(title, entries, details):
            item = WindowsMenuItem(title: title)
            item.subtitle = details.subtitle ?? ""
            item.submenu = windowsMenuItems(for: entries)
        }
        items.append(item)
    }
    if items.last?.kind == .separator { items.removeLast() }
    return items
}

private extension _KeyShortcut {
    /// The keys, as they are written on a keyboard for Windows.
    var shown: String {
        var parts: [String] = []
        if modifiers.contains(.command) { parts.append("Ctrl") }
        if modifiers.contains(.control) { parts.append("Win") }
        if modifiers.contains(.option) { parts.append("Alt") }
        if modifiers.contains(.shift) { parts.append("Shift") }
        let names: [Character: String] = ["\r": "Enter", "\u{1B}": "Esc", "\u{7F}": "Backspace", "\u{8}": "Backspace", "\u{F728}": "Del", "\t": "Tab", " ": "Space",
                                          "\u{F700}": "↑", "\u{F701}": "↓", "\u{F702}": "←", "\u{F703}": "→"]
        return (parts + [names[key] ?? key.uppercased()]).joined(separator: "+")
    }
}
#endif
