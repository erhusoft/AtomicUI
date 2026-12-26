#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

extension PointerStyle {
    /// A picture, with its hot spot as a share of its size (`SwiftUI.PointerStyle.image(_:hotSpot:)`).
    public static func image(_ image: AtomicCore.Image, hotSpot: UnitPoint) -> PointerStyle {
        drawing(hotSpot) { image }
    }

    /// The outline of a shape, filled with black and a white border, with the hot spot in the middle
    /// (`SwiftUI.PointerStyle.shape(_:eoFill:size:)`).
    public static func shape(_ shape: some Shape, eoFill: Bool = false, size: CGSize) -> PointerStyle {
        drawing(.center) {
            shape.fill(Color.black, style: FillStyle(eoFill: eoFill))
                .overlay { shape.stroke(Color.white, lineWidth: 1) }
                .frame(width: size.width, height: size.height)
                .padding(1)
        }
    }

    private static func drawing(_ hotSpot: UnitPoint, @ViewBuilder _ content: @escaping () -> some View) -> PointerStyle {
        nonisolated(unsafe) let content = content
        return PointerStyle(cursor: .image(_PointerImage {
            let renderer = ImageRenderer(content: content())
            renderer.scale = 2
            guard let image = renderer.nsImage else { return nil }
            return NSCursor(image: image, hotSpot: NSPoint(x: image.size.width * hotSpot.x, y: image.size.height * hotSpot.y))
        }))
    }
}
#endif

#if os(Windows)
import AtomicKit
import AtomicCore

extension PointerStyle {
    /// A picture, with its hot spot as a share of its size (`SwiftUI.PointerStyle.image(_:hotSpot:)`).
    public static func image(_ image: AtomicCore.Image, hotSpot: UnitPoint) -> PointerStyle {
        drawing(hotSpot) { image }
    }

    /// The outline of a shape, filled with black and a white border, with the hot spot in the middle
    /// (`SwiftUI.PointerStyle.shape(_:eoFill:size:)`).
    public static func shape(_ shape: some Shape, eoFill: Bool = false, size: CGSize) -> PointerStyle {
        drawing(.center) {
            shape.fill(Color.black, style: FillStyle(eoFill: eoFill))
                .overlay { shape.stroke(Color.white, lineWidth: 1) }
                .frame(width: size.width, height: size.height)
                .padding(1)
        }
    }

    private static func drawing(_ hotSpot: UnitPoint, @ViewBuilder _ content: @escaping () -> some View) -> PointerStyle {
        nonisolated(unsafe) let content = content
        return PointerStyle(cursor: .image(_PointerImage {
            let renderer = ImageRenderer(content: content())
            renderer.scale = 2
            guard let image = renderer.nsImage else { return nil }
            // The share of the height counts from the bottom, as the hot spots of the Mac; those of Windows, from
            // the top.
            return AtomicKit.NSCursor(image: image,
                                      hotSpot: NSPoint(x: image.size.width * hotSpot.x,
                                                       y: image.size.height * (1 - hotSpot.y)))
        }))
    }
}
#endif
