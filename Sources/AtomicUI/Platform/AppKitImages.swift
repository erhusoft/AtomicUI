#if canImport(Darwin)
import AppKit
@_spi(Host) import AtomicCore

/// The image of an asset, from the bundle with that identifier or the main one.
func platformImage(named name: String, bundle: String?) -> NSImage? {
    if let bundle, let found = Bundle(identifier: bundle)?.image(forResource: name) {
        return found
    }
    return NSImage(named: name)
}

/// The system symbol at a size, optionally painted in one color.
func platformSymbol(named name: String, pointSize: Double, color: NSColor? = nil) -> NSImage? {
    var configuration = NSImage.SymbolConfiguration(pointSize: pointSize, weight: .regular)
    if let color {
        configuration = configuration.applying(.init(paletteColors: [color]))
    }
    return NSImage(systemSymbolName: name, accessibilityDescription: nil)?.withSymbolConfiguration(configuration)
}

/// Sizes images the way AppKit draws them. An image that cannot be found takes no room.
struct AppKitImages: PlatformImageProvider {
    func size(of image: Image.Storage, pointSize: Double) -> LayoutSize? {
        let found: NSImage? = switch image {
        case .named(let name, let bundle): platformImage(named: name, bundle: bundle)
        case .system(let name): platformSymbol(named: name, pointSize: pointSize)
        }
        let size = found?.size ?? .zero
        return LayoutSize(width: size.width, height: size.height)
    }
}
#endif
