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
        guard let found = NativeMacRenderer.symbolMetrics(named: name, pointSize: pointSize, weight: weight, imageScale: imageScale.drawn, scale: scale)
        else { return nil }
        return SymbolMetrics(size: found.size, baseline: found.baseline, ink: found.ink, box: found.box, boxBaseline: found.boxBaseline)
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
