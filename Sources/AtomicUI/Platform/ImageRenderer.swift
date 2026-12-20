#if os(macOS)
import Foundation
import CoreGraphics
import class AppKit.NSImage
import class AtomicKit.NSGraphicsContext
@_spi(Host) import AtomicCore

/// Draws a view into an image (`SwiftUI.ImageRenderer`).
///
/// The view is laid out at the size it asks for under `proposedSize`, and drawn by an offscreen hosting view
/// with the same renderer windows use.
@MainActor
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

    public init(content view: Content) {
        content = view
    }

    /// A hosting view of the content, laid out at the size it takes.
    private func hosted() -> (NSHostingView<Content>, CGSize) {
        let hosting = NSHostingView(rootView: content)
        let size = hosting.sizeThatFits(in: proposedSize)
        hosting.frame = CGRect(x: 0, y: 0, width: size.width, height: size.height)
        hosting.layout()
        return (hosting, size)
    }

    /// Draws a laid-out hosting view into `context`, whose user space is in points with y going up.
    private func draw(_ hosting: NSHostingView<Content>, size: CGSize, in context: CGContext) {
        context.saveGState()
        if isOpaque {
            context.setFillColor(CGColor(gray: 1, alpha: 1))
            context.fill(CGRect(origin: .zero, size: size))
        }
        // The hosting view draws top down.
        context.translateBy(x: 0, y: size.height)
        context.scaleBy(x: 1, y: -1)
        AtomicKit.NSGraphicsContext.saveGraphicsState()
        AtomicKit.NSGraphicsContext.current = AtomicKit.NSGraphicsContext(cgContext: context, flipped: true)
        hosting.draw(CGRect(origin: .zero, size: size))
        AtomicKit.NSGraphicsContext.restoreGraphicsState()
        context.restoreGState()
    }

    /// The view drawn at `scale` pixels per point, or `nil` when it has no area.
    public var cgImage: CGImage? {
        let (hosting, size) = hosted()
        let width = Int((size.width * scale).rounded()), height = Int((size.height * scale).rounded())
        guard width > 0, height > 0,
              let context = CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
                                      space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                      bitmapInfo: (isOpaque ? CGImageAlphaInfo.noneSkipLast : .premultipliedLast).rawValue)
        else { return nil }
        context.scaleBy(x: scale, y: scale)
        draw(hosting, size: size, in: context)
        return context.makeImage()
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
        renderer(size) { context in self.draw(hosting, size: size, in: context) }
    }
}
#endif
