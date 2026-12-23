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
        // Two pixels for each point, for what is drawn at any scale.
        let scale = AffineTransform(scale: 2)
        guard let pixels = image.cgImage(forProposedRect: nil, context: nil,
                                         hints: [.ctm: NSAffineTransform(transform: scale)]) else {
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
