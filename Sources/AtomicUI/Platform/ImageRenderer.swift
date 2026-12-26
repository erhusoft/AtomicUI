#if os(macOS)
import Foundation
import class CoreGraphics.CGContext
import class CoreGraphics.CGImage
import enum AtomicGraphics.MacBitmapRenderer
import class AppKit.NSAppearance
import class AppKit.NSImage
import class AtomicKit.NSGraphicsContext
@_spi(Host) import AtomicCore

/// Draws a view into an image (`SwiftUI.ImageRenderer`).
///
/// The view is laid out at the size it asks for under `proposedSize`, and drawn by an offscreen hosting view
/// with the same renderer windows use.
@MainActor @preconcurrency
public final class ImageRenderer<Content: View>: ObservableObject {
    /// The view to draw.
    public var content: Content {
        didSet { objectWillChange.send() }
    }
    /// A description of the image for accessibility. It is not used yet.
    public var label: Text?
    /// The size offered to the view.
    public var proposedSize: ProposedViewSize = .unspecified
    /// Pixels per point of the images made.
    public var scale: CGFloat = 1
    /// Whether the image has no transparent pixels; what is not drawn is white.
    public var isOpaque = false
    /// How colors are stored. Only the default is drawn.
    public var colorMode: ColorRenderingMode = .nonLinear

    /// Whether what the view reads is watched, to tell when another image would be different.
    public var isObservationEnabled = false

    public init(content view: Content) {
        content = view
    }

    /// A hosting view of the content, laid out at the size it takes.
    private func hosted() -> (NSHostingView<Content>, CGSize) {
        let hosting = NSHostingView(unsized: content)
        hosting.imageScale = scale
        // An image is light, however the app looks.
        hosting.appearance = NSAppearance(named: .aqua)
        let size = hosting.sizeThatFits(in: proposedSize)
        hosting.frame = CGRect(x: 0, y: 0, width: size.width, height: size.height)
        hosting.layout()
        return (hosting, size)
    }

    /// Draws the hosting view into a context already configured for top-down drawing.
    private func draw(_ hosting: NSHostingView<Content>, size: CGSize, in context: CGContext) {
        AtomicKit.NSGraphicsContext.saveGraphicsState()
        defer { AtomicKit.NSGraphicsContext.restoreGraphicsState() }
        AtomicKit.NSGraphicsContext.current = AtomicKit.NSGraphicsContext(cgContext: context, flipped: true)
        hosting.draw(CGRect(origin: .zero, size: size))
    }

    /// The view drawn at `scale` pixels per point, or `nil` when it has no area.
    public var cgImage: CGImage? {
        let (hosting, given) = hosted()
        // A pixel that is only partly taken is in the image.
        func whole(_ length: CGFloat) -> CGFloat { (length * scale - 0.001).rounded(.up) / scale }
        let size = CGSize(width: whole(given.width), height: whole(given.height))
        return MacBitmapRenderer.image(size: .init(width: size.width, height: size.height),
                                       scale: Double(scale), opaque: isOpaque) { context in
            self.draw(hosting, size: size, in: context)
        }
    }

    /// The view drawn at `scale` pixels per point, with its size in points.
    public var nsImage: AppKit.NSImage? {
        guard let image = cgImage else { return nil }
        return AppKit.NSImage(cgImage: image, size: CGSize(width: CGFloat(image.width) / scale,
                                                           height: CGFloat(image.height) / scale))
    }

    /// Hands `renderer` the size of the view in points and a function that draws it into a context whose user space
    /// is in points with y going up, such as a PDF page.
    public func render(rasterizationScale: CGFloat = 1, renderer: (CGSize, (CGContext) -> Void) -> Void) {
        let (hosting, size) = hosted()
        renderer(size) { context in
            MacBitmapRenderer.draw(in: context, size: .init(width: size.width, height: size.height),
                                   opaque: self.isOpaque) { context in
                self.draw(hosting, size: size, in: context)
            }
        }
    }
}
#elseif os(Windows)
import Foundation
import AtomicGraphics
import AtomicRender
import AtomicKit
@_spi(Host) import AtomicCore

/// Draws a view into an image (`SwiftUI.ImageRenderer`).
///
/// The view is laid out at the size it asks for under `proposedSize`, and drawn by an offscreen hosting view into the
/// pixels that `WindowsRenderer` makes of it.
@MainActor @preconcurrency
public final class ImageRenderer<Content: View>: ObservableObject {
    /// The view to draw.
    public var content: Content {
        didSet { objectWillChange.send() }
    }
    /// A description of the image for accessibility. It is not used yet.
    public var label: Text?
    /// The size offered to the view.
    public var proposedSize: ProposedViewSize = .unspecified
    /// Pixels per point of the images made.
    public var scale: CGFloat = 1
    /// Whether the image has no transparent pixels. Only the default is drawn.
    public var isOpaque = false
    /// How colors are stored. Only the default is drawn.
    public var colorMode: ColorRenderingMode = .nonLinear

    /// Whether what the view reads is watched, to tell when another image would be different.
    public var isObservationEnabled = false

    public init(content view: Content) {
        content = view
    }

    /// A hosting view of the content, laid out at the size it takes.
    private func hosted() -> (NSHostingView<Content>, CGSize) {
        let hosting = NSHostingView(unsized: content)
        let size = hosting.sizeThatFits(in: proposedSize)
        hosting.frame = NSRect(x: 0, y: 0, width: size.width, height: size.height)
        hosting.layout()
        return (hosting, size)
    }

    /// The view drawn at `scale` pixels per point, or `nil` when it has no area.
    public var nsImage: NSImage? {
        let (hosting, given) = hosted()
        // A pixel that is only partly taken is in the image.
        func whole(_ length: CGFloat) -> CGFloat { (length * scale - 0.001).rounded(.up) / scale }
        let size = CGSize(width: whole(given.width), height: whole(given.height))
        guard size.width > 0, size.height > 0, let list = try? hosting.windowsDisplayList() else { return nil }
        let renderer = WindowsRenderer(imageResolver: WindowsHostingRenderers.imageResolver)
        let wide = Int(size.width * scale), high = Int(size.height * scale)
        guard var pixels = try? renderer.pixels(of: list, width: wide, height: high, scale: Double(scale)) else { return nil }
        // The renderer gives the pixels in the order of Windows, blue first; the images of AtomicKit want red first.
        var index = 0
        while index < pixels.count {
            (pixels[index], pixels[index + 2]) = (pixels[index + 2], pixels[index])
            index += 4
        }
        return NSImage(pixels: pixels, pixelsWide: wide, pixelsHigh: high,
                       size: NSSize(width: size.width, height: size.height))
    }
}
#endif
