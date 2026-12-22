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

/// Keeps the sizes and the baselines of the system symbols, which never change: making the image of one is slow.
private enum SymbolSizes {
    private struct Key: Hashable {
        let name: String
        let pointSize: Double
        let weight: Double
    }

    private static let lock = NSLock()
    private nonisolated(unsafe) static var known: [Key: (size: LayoutSize, baseline: Double)] = [:]

    /// The size of a symbol and how far below its top its baseline is.
    static func metrics(named name: String, pointSize: Double, weight: Double) -> (size: LayoutSize, baseline: Double) {
        let key = Key(name: name, pointSize: pointSize, weight: weight)
        lock.lock()
        defer { lock.unlock() }
        if let found = known[key] { return found }
        let image = NSImage(systemSymbolName: name, pointSize: pointSize, weight: weight)
        let size = LayoutSize(width: image?.size.width ?? 0, height: image?.size.height ?? 0)
        let metrics = (size, size.height - (image?.alignmentRect.origin.y ?? 0))
        if known.count >= 1024 { known.removeAll(keepingCapacity: true) }
        known[key] = metrics
        return metrics
    }
}

/// Sizes images the way AppKit draws them. An image that cannot be found takes no room.
struct AppKitImages: PlatformImageProvider {
    func size(of image: Image.Storage, pointSize: Double) -> LayoutSize? {
        size(of: image, pointSize: pointSize, weight: nil)
    }

    func symbolBaseline(of image: Image.Storage, pointSize: Double, weight: Double?) -> Double? {
        guard case .system(let name) = image else { return nil }
        return SymbolSizes.metrics(named: name, pointSize: pointSize, weight: weight ?? 400).baseline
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
            return SymbolSizes.metrics(named: name, pointSize: pointSize, weight: weight ?? 400).size
        case .loaded:
            return .zero
        }
    }
}
#endif
