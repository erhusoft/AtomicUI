#if os(macOS)
import Foundation
import class CoreGraphics.CGImage
import enum AtomicGraphics.MacImageDecoder
import AtomicKit
@_spi(Host) import AtomicCore

/// The image of an asset, from the bundle with that identifier or the main one.
func platformImage(named name: String, bundle: String?) -> NSImage? {
    NSImage(named: name, bundleIdentifier: bundle)
}

/// The system symbol at a size, optionally painted in one color.
func platformSymbol(named name: String, pointSize: Double, color: NSColor? = nil) -> NSImage? {
    NSImage(systemSymbolName: name, pointSize: pointSize, color: color)
}

/// Keeps decoded images available for later frames.
enum DecodedImages {
    private nonisolated(unsafe) static let cache = NSCache<NSData, MacImageDecoder.DecodedImage>()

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
        let found: NSImage? = switch image {
        case .named(let name, let bundle): platformImage(named: name, bundle: bundle)
        case .system(let name): platformSymbol(named: name, pointSize: pointSize)
        case .loaded: nil
        }
        let size = found?.size ?? .zero
        return LayoutSize(width: size.width, height: size.height)
    }
}
#endif
