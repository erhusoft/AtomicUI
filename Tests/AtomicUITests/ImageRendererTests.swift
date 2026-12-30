#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicUI

private let red = Color(red: 1, green: 0, blue: 0)
private let blue = Color(red: 0, green: 0, blue: 1)

/// The RGBA bytes of a pixel of `image`, top row first.
private func pixel(_ image: CGImage, _ x: Int, _ y: Int) -> (UInt8, UInt8, UInt8, UInt8) {
    let context = CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                            bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
    context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
    let bytes = context.data!.bindMemory(to: UInt8.self, capacity: image.width * image.height * 4)
    let i = (y * image.width + x) * 4
    return (bytes[i], bytes[i + 1], bytes[i + 2], bytes[i + 3])
}

@Suite(.serialized)
@MainActor
struct ImageRendererTests {
    @Test func rendersAViewAtItsOwnSizeAndScale() throws {
        let renderer = ImageRenderer(content: HStack(spacing: 0) {
            red.frame(width: 20, height: 10)
            blue.frame(width: 20, height: 10)
        })
        renderer.scale = 2
        let image = try #require(renderer.cgImage)
        #expect(image.width == 80 && image.height == 20)
        let left = pixel(image, 10, 10), right = pixel(image, 70, 10)
        #expect(left.0 > 200 && left.2 < 50 && left.3 > 200)
        #expect(right.2 > 200 && right.0 < 50)
    }

    @Test func theTopOfTheViewIsTheTopOfTheImage() throws {
        let renderer = ImageRenderer(content: VStack(spacing: 0) {
            red.frame(width: 10, height: 10)
            blue.frame(width: 10, height: 10)
        })
        let image = try #require(renderer.cgImage)
        #expect(pixel(image, 5, 2).0 > 200)
        #expect(pixel(image, 5, 17).2 > 200)
    }

    @Test func aProposedSizeSizesFlexibleContent() throws {
        let renderer = ImageRenderer(content: red)
        renderer.proposedSize = ProposedViewSize(width: 30, height: 12)
        let image = try #require(renderer.cgImage)
        #expect(image.width == 30 && image.height == 12)
    }

    @Test func transparentWhereNothingIsDrawnUnlessOpaque() throws {
        let renderer = ImageRenderer(content: Circle().fill(red).frame(width: 20, height: 20))
        let corner = pixel(try #require(renderer.cgImage), 0, 0)
        #expect(corner.3 == 0)
        renderer.isOpaque = true
        #expect(pixel(try #require(renderer.cgImage), 0, 0).3 == 255)
    }

    @Test func invalidScalesAndEmptyContentDoNotProduceABitmap() {
        let renderer = ImageRenderer(content: red.frame(width: 25, height: 15))
        for scale in [CGFloat.zero, -1, .infinity, .nan, .greatestFiniteMagnitude] {
            renderer.scale = scale
            #expect(renderer.cgImage == nil)
        }
        let empty = ImageRenderer(content: red.frame(width: 0, height: 15))
        #expect(empty.cgImage == nil)
    }

    @Test func nsImageAndCustomRenderingHaveThePointSize() throws {
        let renderer = ImageRenderer(content: red.frame(width: 25, height: 15))
        renderer.scale = 3
        let image = try #require(renderer.nsImage)
        #expect(image.size == NSSize(width: 25, height: 15))
        var drawnSize = CGSize.zero
        var drew = false
        renderer.render { size, draw in
            drawnSize = size
            let context = CGContext(data: nil, width: 25, height: 15, bitsPerComponent: 8, bytesPerRow: 100,
                                    space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                    bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue)!
            context.translateBy(x: 1, y: 2)
            let originalTransform = context.ctm
            draw(context)
            let restored = context.ctm
            #expect([restored.a, restored.b, restored.c, restored.d, restored.tx, restored.ty] ==
                    [originalTransform.a, originalTransform.b, originalTransform.c, originalTransform.d,
                     originalTransform.tx, originalTransform.ty])
            drew = context.makeImage().map { pixel($0, 12, 7).0 > 200 } ?? false
        }
        #expect(drawnSize == CGSize(width: 25, height: 15))
        #expect(drew)
    }
}
#endif
