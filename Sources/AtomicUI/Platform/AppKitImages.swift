#if os(macOS)
import AppKit
import ImageIO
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

/// Decodes the images that arrive as bytes, turned the way their camera says, and keeps them for the next frames.
enum DecodedImages {
    private nonisolated(unsafe) static let cache = NSCache<NSData, CGImage>()

    static func image(for data: Data) -> CGImage? {
        if let found = cache.object(forKey: data as NSData) { return found }
        guard let source = CGImageSourceCreateWithData(data as CFData, nil), let size = pixelSize(of: source),
              let image = CGImageSourceCreateThumbnailAtIndex(source, 0, [
                  kCGImageSourceCreateThumbnailFromImageAlways: true,
                  kCGImageSourceCreateThumbnailWithTransform: true,
                  kCGImageSourceThumbnailMaxPixelSize: max(size.width, size.height),
              ] as CFDictionary) else { return nil }
        cache.setObject(image, forKey: data as NSData, cost: image.bytesPerRow * image.height)
        return image
    }

    /// The pixels of the image as it is seen, or `nil` when the bytes are not an image.
    static func pixelSize(of source: CGImageSource) -> (width: Int, height: Int)? {
        guard let properties = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any],
              let width = properties[kCGImagePropertyPixelWidth] as? Int,
              let height = properties[kCGImagePropertyPixelHeight] as? Int else { return nil }
        // Orientations from 5 on lie on their side.
        let isSideways = (properties[kCGImagePropertyOrientation] as? Int ?? 1) >= 5
        return isSideways ? (height, width) : (width, height)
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
