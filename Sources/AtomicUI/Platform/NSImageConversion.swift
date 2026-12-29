#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore
@_spi(Host) import AtomicRender

extension AtomicCore.Image {
    /// The image of AppKit, at its size (`SwiftUI.Image.init(nsImage:)`). One that is a template is drawn in the
    /// foreground color.
    public init(nsImage: AppKit.NSImage) {
        self.init(_loaded: LoadedNSImages.image(for: nsImage))
        label = nsImage.accessibilityDescription.map { Text(verbatim: $0) }
    }
}

/// Keeps the pixels of the images of AppKit for as long as they live, so that a view made again shows the same ones.
private enum LoadedNSImages {
    private nonisolated(unsafe) static let known = NSMapTable<AppKit.NSImage, _ImageData>.weakToStrongObjects()
    private static let lock = NSLock()

    static func image(for image: AppKit.NSImage) -> _ImageData {
        lock.lock()
        defer { lock.unlock() }
        let size = image.size
        if let data = known.object(forKey: image), data.width == Double(size.width), data.height == Double(size.height) {
            return data
        }
        // Preserve the native pixel grid of single-representation bitmap NSImages so `.interpolation(.none)` shows
        // exact nearest-neighbor pixels instead of a pre-upscaled 2x image.
        let pixels: CGImage?
        if image.representations.count == 1,
           let bitmap = image.representations.first as? AppKit.NSBitmapImageRep,
           let native = bitmap.cgImage {
            pixels = native
        } else {
            // Two pixels for each point, for vector or multi-representation images drawn at any scale.
            let scale = AffineTransform(scale: 2)
            pixels = image.cgImage(forProposedRect: nil, context: nil,
                                   hints: [.ctm: NSAffineTransform(transform: scale)])
        }
        guard let pixels else {
            return _ImageData(Data(), width: Double(size.width), height: Double(size.height))
        }
        let data = _ImageData(RenderBitmap(native: pixels), width: Double(size.width), height: Double(size.height),
                              isTemplate: image.isTemplate)
        known.setObject(data, forKey: image)
        return data
    }
}

extension AppKit.NSImage {
    /// The image of a view, for what AppKit shows.
    convenience init?(_ data: _ImageData) {
        let pixels: CGImage?
        if let bitmap = data.bitmap {
            pixels = CFGetTypeID(bitmap.native) == CGImage.typeID ? (bitmap.native as! CGImage) : nil
        } else {
            pixels = DecodedImages.image(for: data.data)
        }
        guard let pixels else { return nil }
        self.init(cgImage: pixels, size: CGSize(width: data.width, height: data.height))
        isTemplate = data.isTemplate
    }
}
#endif

#if os(Windows)
import AtomicKit
import AtomicRender
@_spi(Host) import AtomicCore

/// Keeps the images of AtomicKit with theirs, so that a view made again shows the same ones, and an image can be
/// handed back (`LoadedNSImages` on the Mac).
@MainActor enum WindowsNSImages {
    private struct Entry {
        weak var image: AtomicKit.NSImage?
        let data: _ImageData
    }
    private nonisolated(unsafe) static var known: [ObjectIdentifier: Entry] = [:]

    static func image(for image: AtomicKit.NSImage) -> _ImageData {
        let key = ObjectIdentifier(image)
        if let found = known[key], found.image === image,
           found.data.width == image.size.width, found.data.height == image.size.height {
            return found.data
        }
        if known.count >= 64 {
            known = known.filter { $0.value.image != nil }
        }
        let data = _ImageData(RenderBitmap(native: image), width: image.size.width, height: image.size.height,
                              isTemplate: image.isTemplate)
        known[key] = Entry(image: image, data: data)
        return data
    }

    /// The image of AtomicKit that made `data`, when there is one. One that comes from elsewhere cannot be made, for
    /// the pictures of Windows cannot be taken back to pixels.
    static func image(for data: _ImageData) -> AtomicKit.NSImage? {
        let found = known.first { $0.value.data === data }?.value
        guard let found, let original = found.image, !original.pixels.isEmpty else { return nil }
        let image = AtomicKit.NSImage(pixels: original.pixels, pixelsWide: original.pixelsWide,
                                      pixelsHigh: original.pixelsHigh, size: original.size)
        image.isTemplate = found.data.isTemplate
        image.accessibilityDescription = original.accessibilityDescription
        return image
    }
}

extension AtomicKit.NSImage {
    /// The image of the views, for what AtomicKit shows (`AppKit.NSImage(_ data:)` on the Mac). One that came from an
    /// image of AtomicKit, or one whose data holds an image of AtomicKit, comes back with its pixels.
    public convenience init?(_ data: _ImageData) {
        let found: AtomicKit.NSImage?
        if let bitmap = data.bitmap, let image = bitmap.native as? AtomicKit.NSImage, !image.pixels.isEmpty {
            found = image
        } else {
            nonisolated(unsafe) let data = data
            found = MainActor.assumeIsolated { WindowsNSImages.image(for: data) }
        }
        guard let found, !found.pixels.isEmpty else { return nil }
        self.init(pixels: found.pixels, pixelsWide: found.pixelsWide, pixelsHigh: found.pixelsHigh, size: found.size)
        isTemplate = data.isTemplate
        accessibilityDescription = found.accessibilityDescription
    }
}
#endif
