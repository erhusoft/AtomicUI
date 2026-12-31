// The measurer of text and the provider of images of the system: on the Mac they come from AppKit and CoreGraphics, and
// on Windows from DirectWrite and the decoders of AtomicGraphics. The menus and keys of Windows are here too, as they
// are what the hosting views of Windows need from its system.

#if os(macOS)
#if os(macOS)
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicRender

/// The font text is both measured and drawn with: the named one, or the system font when it is not installed.
func platformFont(name: String, size: Double, isBold: Bool, isItalic: Bool) -> AtomicKit.NSFont {
    NSFont(name: name, size: size, weight: isBold ? .bold : .regular, isBold: isBold, isItalic: isItalic)
}

/// Measures text the way AtomicRender draws it: the same font, attributes, lines and ellipsis.
struct AppKitTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room
        let size = RenderTextMeasures.of(text.renderText).measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
    }

    func spacing(of text: Text) -> TextSpacing? {
        let text = text.renderText
        guard !text.string.isEmpty else { return TextSpacing(above: 0, below: 0) }
        let spacing = RenderTextMeasures.of(text).spacing
        return TextSpacing(above: spacing.above, below: spacing.below, leading: spacing.leading)
    }

    func capHeight(of font: Font?) -> Double? {
        RenderTextMeasures.capHeight(of: Text(verbatim: "").font(font).renderText)
    }

    func fieldLineHeight(of font: Font?, isIdeal: Bool) -> Double? {
        RenderTextMeasures.fieldLineHeight(of: Text(verbatim: "").font(font).renderText, isIdeal: isIdeal)
    }

    func baselines(of text: Text, width: Double) -> (first: Double, last: Double)? {
        RenderTextMeasures.of(text.renderText).measure(width: max(1, width)).baselines
    }

    func prepared(_ text: Text) -> (any PreparedText)? { AppKitPreparedText(text.renderText) }

    func lines(of text: RenderText, in size: LayoutSize) -> RenderTextLines {
        .of(text, width: Double(size.width), height: Double(size.height))
    }
}

private final class AppKitPreparedText: PreparedText {
    private let measures: RenderTextMeasures
    let spacing: TextSpacing?

    init(_ text: RenderText) {
        measures = .of(text)
        if text.string.isEmpty {
            spacing = TextSpacing(above: 0, below: 0)
        } else {
            let given = measures.spacing
            spacing = TextSpacing(above: given.above, below: given.below, leading: given.leading)
        }
    }

    func size(proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room
        let size = measures.measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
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
#endif

#if os(macOS)
import Foundation
import class CoreGraphics.CGImage
import enum AtomicGraphics.MacImageDecoder
import AtomicKit
import AtomicRender
@_spi(Host) import AtomicCore

/// The image of an asset, from the bundle with that identifier or the main one.
func platformImage(named name: String, bundle: String?) -> AtomicKit.NSImage? {
    NSImage(named: name, bundleIdentifier: bundle)
}

/// The system symbol at a size, optionally painted in one color.
func platformSymbol(named name: String, pointSize: Double, color: AtomicKit.NSColor? = nil) -> AtomicKit.NSImage? {
    NSImage(systemSymbolName: name, pointSize: pointSize, color: color)
}

/// Keeps decoded images available for later frames.
enum DecodedImages {
    /// It lets go of them by itself when there is little memory left.
    private nonisolated(unsafe) static let cache = {
        let cache = NSCache<NSData, MacImageDecoder.DecodedImage>()
        // Room for what a window may show at once: those that do not fit are decoded for every frame.
        cache.totalCostLimit = Int(ProcessInfo.processInfo.physicalMemory / 32)
        return cache
    }()

    static func image(for data: Data) -> CGImage? {
        decoded(for: data)?.image
    }

    static func pixelSize(for data: Data) -> (width: Int, height: Int)? {
        guard let decoded = decoded(for: data) else { return nil }
        return (decoded.pixelWidth, decoded.pixelHeight)
    }

    private static func decoded(for data: Data) -> MacImageDecoder.DecodedImage? {
        let key = data as NSData
        if let found = cache.object(forKey: key) { return found }
        guard let decoded = MacImageDecoder.decode(data) else { return nil }
        cache.setObject(decoded, forKey: key, cost: decoded.image.bytesPerRow * decoded.image.height)
        return decoded
    }
}

/// Sizes images the way AppKit draws them. An image that cannot be found takes no room.
struct AppKitImages: PlatformImageProvider {
    func size(of image: Image.Storage, pointSize: Double) -> LayoutSize? {
        size(of: image, pointSize: pointSize, weight: nil)
    }

    func symbol(named name: String, pointSize: Double, weight: Double, imageScale: Image.Scale, scale: Double) -> SymbolMetrics? {
        guard let found = RenderSymbols.metrics(named: name, pointSize: pointSize, weight: weight, imageScale: imageScale.drawn, scale: scale)
        else { return nil }
        return SymbolMetrics(size: LayoutSize(width: found.size.width, height: found.size.height), baseline: found.baseline,
                             ink: LayoutRect(x: found.ink.minX, y: found.ink.minY, width: found.ink.width, height: found.ink.height),
                             box: LayoutSize(width: found.box.width, height: found.box.height), boxBaseline: found.boxBaseline)
    }

    func spacing(pointSize: Double) -> TextSpacing? {
        let above = (pointSize * 0.1375).rounded()
        return TextSpacing(above: above, below: above + 1, isSymbol: true)
    }

    func size(of image: Image.Storage, pointSize: Double, weight: Double?) -> LayoutSize? {
        switch image {
        case .named(let name, let bundle):
            let size = platformImage(named: name, bundle: bundle)?.size ?? .zero
            return LayoutSize(width: size.width, height: size.height)
        case .system(let name):
            return symbol(named: name, pointSize: pointSize, weight: weight ?? 400, imageScale: .medium, scale: 1)?.size ?? .zero
        case .loaded:
            return .zero
        }
    }
}
#endif

#elseif os(Windows)
#if os(Windows)
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicRender
import Foundation

/// Measures text the way `WindowsRenderer` draws it: what `AppKitTextMeasurer` does on the Mac.
struct WindowsTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room
        let size = RenderTextMeasures.of(text.renderText).measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
    }

    func spacing(of text: Text) -> TextSpacing? {
        let text = text.renderText
        guard !text.string.isEmpty else { return TextSpacing(above: 0, below: 0) }
        let spacing = RenderTextMeasures.of(text).spacing
        return TextSpacing(above: spacing.above, below: spacing.below, leading: spacing.leading)
    }

    func capHeight(of font: Font?) -> Double? {
        RenderTextMeasures.capHeight(of: Text(verbatim: "").font(font).renderText)
    }

    func fieldLineHeight(of font: Font?, isIdeal: Bool) -> Double? {
        RenderTextMeasures.fieldLineHeight(of: Text(verbatim: "").font(font).renderText, isIdeal: isIdeal)
    }

    func baselines(of text: Text, width: Double) -> (first: Double, last: Double)? {
        RenderTextMeasures.of(text.renderText).measure(width: max(1, width)).baselines
    }

    func prepared(_ text: Text) -> (any PreparedText)? { WindowsPreparedText(text.renderText) }

    func lines(of text: RenderText, in size: LayoutSize) -> RenderTextLines {
        .of(text, width: Double(size.width), height: Double(size.height))
    }
}

private final class WindowsPreparedText: PreparedText {
    private let measures: RenderTextMeasures
    let spacing: TextSpacing?

    init(_ text: RenderText) {
        measures = .of(text)
        if text.string.isEmpty {
            spacing = TextSpacing(above: 0, below: 0)
        } else {
            let given = measures.spacing
            spacing = TextSpacing(above: given.above, below: given.below, leading: given.leading)
        }
    }

    func size(proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room
        let size = measures.measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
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
        guard let found = RenderSymbols.metrics(named: name, pointSize: pointSize, weight: weight, imageScale: imageScale.drawn, scale: scale)
        else { return nil }
        return SymbolMetrics(size: LayoutSize(width: found.size.width, height: found.size.height), baseline: found.baseline,
                             ink: LayoutRect(x: found.ink.minX, y: found.ink.minY, width: found.ink.width, height: found.ink.height),
                             box: LayoutSize(width: found.box.width, height: found.box.height), boxBaseline: found.boxBaseline)
    }
}

extension NSEvent {
    var heldModifiers: EventModifiers { EventModifiers(modifierFlags) }

    /// The key, by the character AppKit gives it with no modifier but Shift, as on the Mac.
    func input(_ phase: _KeyInput.Phase) -> _KeyInput? {
        guard let key = charactersIgnoringModifiers?.lowercased().first else { return nil }
        return _KeyInput(key: key, characters: characters ?? String(key), modifiers: heldModifiers, phase: phase)
    }

    /// What the key asks of a text: the keys of Windows, with Control where the Mac has Option or Command.
    var edit: TextInputEvent? {
        let held = heldModifiers, isExtending = held.contains(.shift), byWords = held.contains(.command) || held.contains(.option)
        switch charactersIgnoringModifiers?.unicodeScalars.first?.value {
        case 0xF702: return .move(byWords ? .wordLeft : .left, extending: isExtending)
        case 0xF703: return .move(byWords ? .wordRight : .right, extending: isExtending)
        case 0xF700: return .move(.up, extending: isExtending)
        case 0xF701: return .move(.down, extending: isExtending)
        case 0xF729: return .move(byWords ? .documentStart : .start, extending: isExtending)
        case 0xF72B: return .move(byWords ? .documentEnd : .end, extending: isExtending)
        case 0x7F: return byWords ? .delete(.wordLeft) : .deleteBackward
        case 0xF728: return .delete(byWords ? .wordRight : .right)
        case 0x0D: return .submit
        case 0x09: return isExtending ? .focusPrevious : .focusNext
        default: break
        }
        // The keys of functions type characters of their own, which are not text.
        guard !held.contains(.command), let characters, !characters.isEmpty,
              characters.unicodeScalars.allSatisfy({ $0.value >= 0x20 && $0.value != 0x7F && !(0xF700...0xF8FF).contains($0.value) })
        else { return nil }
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

/// The items of a menu, for `NSMenu`. Separators that separate nothing are left out.
@MainActor func windowsMenuItems(for entries: [_MenuEntry]) -> [NSMenuItem] {
    var items: [NSMenuItem] = []
    for entry in entries {
        let item: NSMenuItem
        switch entry {
        case let .action(title, action, shortcut, details):
            item = NSMenuItem(title: title, action: {
                Update.begin()
                action()
                Update.end()
            })
            item.show(shortcut)
            item.show(details)
        case let .disabled(title, shortcut, details):
            item = NSMenuItem(title: title)
            item.isEnabled = false
            item.show(shortcut)
            item.show(details)
        case .separator:
            if items.last?.isSeparatorItem ?? true { continue }
            item = .separator()
        case let .header(title):
            item = .sectionHeader(title: title)
        case let .submenu(title, entries, details):
            item = NSMenuItem(title: title)
            item.subtitle = details.subtitle
            item.submenu = NSMenu(items: windowsMenuItems(for: entries), title: title)
        }
        items.append(item)
    }
    if items.last?.isSeparatorItem == true { items.removeLast() }
    return items
}

extension NSMenu {
    /// A menu with these items, which are enabled as they say.
    convenience init(items: [NSMenuItem], title: String = "") {
        self.init(title: title)
        autoenablesItems = false
        self.items = items
    }
}

private extension NSMenuItem {
    func show(_ shortcut: _KeyShortcut?) {
        guard let shortcut else { return }
        keyEquivalent = String(shortcut.key)
        var flags: NSEventModifierFlags = []
        if shortcut.modifiers.contains(.command) { flags.insert(.command) }
        if shortcut.modifiers.contains(.shift) { flags.insert(.shift) }
        if shortcut.modifiers.contains(.option) { flags.insert(.option) }
        if shortcut.modifiers.contains(.control) { flags.insert(.control) }
        keyEquivalentModifierMask = flags
    }

    func show(_ details: _MenuItemDetails) {
        state = details.mark == .on ? .on : details.mark == .mixed ? .mixed : .off
        subtitle = details.subtitle
    }
}
#endif
#endif
