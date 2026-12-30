#if canImport(AppKit)
import Testing
import AppKit
@_spi(Host) @testable import AtomicUI

/// Shaders, the filters of a canvas and the shadows of styles, as SwiftUI draws them.
@Suite(.serialized) @MainActor
struct ShaderAndInnerShadowTests {
    // The one that AtomicRender is tested with.
    private let library = ShaderLibrary(url: URL(fileURLWithPath: #filePath + "/../../../../AtomicRender/Tests/AtomicRenderTests/Fixtures/shaders.metallib")
        .standardizedFileURL)
    private let red = Color(red: 1, green: 0, blue: 0), green = Color(red: 0, green: 1, blue: 0), blue = Color(red: 0, green: 0, blue: 1)

    /// The pixels of a view in 100 × 60 points.
    private func pixels(_ view: some View, _ places: (Int, Int)...) throws -> [[Int]] {
        let image = try #require(ImageRenderer(content: view.frame(width: 100, height: 60)).cgImage)
        let context = try #require(CGContext(data: nil, width: image.width, height: image.height, bitsPerComponent: 8,
                                             bytesPerRow: image.width * 4, space: CGColorSpace(name: CGColorSpace.sRGB)!,
                                             bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        context.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let bytes = try #require(context.data).bindMemory(to: UInt8.self, capacity: image.width * image.height * 4)
        return places.map { x, y in (0..<4).map { Int(bytes[(y * image.width + x) * 4 + $0]) } }
    }

    private func expect(_ seen: [[Int]], _ colors: [[Int]], sourceLocation: SourceLocation = #_sourceLocation) {
        let isNear = seen.count == colors.count && zip(seen, colors).allSatisfy { zip($0, $1).allSatisfy { abs($0 - $1) <= 4 } }
        #expect(isNear, "\(seen) instead of \(colors)", sourceLocation: sourceLocation)
    }

    @Test func effectsApplyToEachViewByItself() throws {
        let two = HStack(spacing: 20) { red.frame(width: 20, height: 20); red.frame(width: 20, height: 20) }
        // Between both there is nothing to color, while in a group there is.
        let shader = library.fill(.color(green))
        expect(try pixels(two.colorEffect(shader), (30, 30), (50, 30)), [[0, 255, 0, 255], [0, 0, 0, 0]])
        expect(try pixels(two.compositingGroup().colorEffect(shader), (30, 30), (50, 30)), [[0, 255, 0, 255], [0, 255, 0, 255]])
        expect(try pixels(two.colorEffect(shader, isEnabled: false), (30, 30)), [[255, 0, 0, 255]])
    }

    @Test func positionsAreThoseOfTheModifiedView() throws {
        let two = HStack(spacing: 0) { red; red }.frame(width: 80, height: 40)
        expect(try pixels(two.colorEffect(library.ramp(.boundingRect)), (10, 10), (89, 49)), [[2, 3, 0, 255], [253, 252, 0, 255]])
        let moved = red.frame(width: 20, height: 20).distortionEffect(library.shifted(.float2(-10.0, 0.0)), maxSampleOffset: CGSize(width: 10, height: 0))
        expect(try pixels(moved, (42, 30), (65, 30)), [[0, 0, 0, 0], [255, 0, 0, 255]])
        let visual = red.frame(width: 80, height: 40).visualEffect { [library] content, _ in content.colorEffect(library.ramp(.boundingRect)) }
        expect(try pixels(visual, (89, 10)), [[253, 3, 0, 255]])
    }

    @Test func aShaderIsAStyle() throws {
        let checks = library.checks(.float(10), .color(green), .color(blue))
        expect(try pixels(Rectangle().fill(checks).frame(width: 80, height: 40), (15, 15), (25, 15)), [[0, 255, 0, 255], [0, 0, 255, 255]])
        expect(try pixels(Canvas { context, _ in
            context.fill(Path(CGRect(x: 0, y: 0, width: 50, height: 60)), with: .shader(checks))
        }, (5, 5), (15, 5), (60, 5)), [[0, 255, 0, 255], [0, 0, 255, 255], [0, 0, 0, 0]])
    }

    @Test func aCanvasHasTheOtherFilters() throws {
        let square = Path(CGRect(x: 20, y: 20, width: 20, height: 20))
        expect(try pixels(Canvas { [red, green] context, _ in
            context.addFilter(.alphaThreshold(min: 0.5, color: green))
            context.fill(square, with: .color(red.opacity(0.6)))
        }, (30, 30), (10, 30)), [[0, 255, 0, 255], [0, 0, 0, 0]])
        expect(try pixels(Canvas { [red, library] context, _ in
            context.addFilter(.colorShader(library.swapped()))
            context.fill(square, with: .color(red))
        }, (30, 30)), [[0, 0, 255, 255]])
        expect(try pixels(Canvas { [red, blue] context, _ in
            context.addFilter(.shadow(color: blue, radius: 0, x: 10, options: .shadowOnly))
            context.fill(square, with: .color(red))
        }, (25, 30), (45, 30)), [[0, 0, 0, 0], [0, 0, 255, 255]])
    }

    @Test func aCanvasDrawsWithCoreGraphics() throws {
        expect(try pixels(Canvas { [red] context, _ in
            context.fill(Path(CGRect(x: 0, y: 0, width: 100, height: 60)), with: .color(red))
            context.translateBy(x: 10, y: 10)
            context.opacity = 0.5
            context.withCGContext { drawing in
                drawing.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
                drawing.fill(CGRect(x: 0, y: 0, width: 20, height: 5))
            }
        }, (5, 12), (15, 12), (15, 18)), [[255, 0, 0, 255], [127, 0, 128, 255], [255, 0, 0, 255]])
    }

    @Test func whatWasDrawnBeforeAnErrorStays() throws {
        expect(try pixels(Canvas { context, _ in
            try? context.withCGContext { drawing in
                drawing.setFillColor(CGColor(srgbRed: 0, green: 0, blue: 1, alpha: 1))
                drawing.fill(CGRect(x: 0, y: 0, width: 20, height: 5))
                throw CancellationError()
            }
        }, (5, 2)), [[0, 0, 255, 255]])
    }

    @Test func innerShadowsAreOnWhatIsDrawn() throws {
        let inner = ShadowStyle.inner(color: blue, radius: 0, x: 5, y: 0)
        let expected = [[0, 0, 0, 0], [0, 0, 255, 255], [255, 0, 0, 255]]
        expect(try pixels(Rectangle().fill(red.shadow(inner)).frame(width: 40, height: 40), (28, 30), (32, 30), (50, 30)), expected)
        // The style of the views inside too.
        expect(try pixels(Rectangle().frame(width: 40, height: 40).foregroundStyle(red.shadow(inner)), (28, 30), (32, 30), (50, 30)), expected)
        expect(try pixels(Rectangle().strokeBorder(red.shadow(inner), lineWidth: 10).frame(width: 40, height: 40),
                                  (28, 30), (32, 30), (37, 30), (50, 30)), [[0, 0, 0, 0], [0, 0, 255, 255], [255, 0, 0, 255], [0, 0, 0, 0]])
        // It is as faint as what is under it, and goes over it.
        expect(try pixels(Rectangle().fill(red.opacity(0.5).shadow(inner)).frame(width: 40, height: 40), (32, 30), (50, 30)),
                       [[64, 0, 128, 191], [128, 0, 0, 128]])
    }

    @Test func theFirstOfSeveralShadowsIsAbove() throws {
        let style = red.shadow(.drop(color: blue, radius: 0, x: 10)).shadow(.drop(color: green, radius: 0, x: 20))
        expect(try pixels(Rectangle().fill(style).frame(width: 20, height: 20), (50, 30), (65, 30), (75, 30)),
                       [[255, 0, 0, 255], [0, 0, 255, 255], [0, 255, 0, 255]])
    }

    @Test func innerShadowsDoNotReachTheOthers() throws {
        let style = red.shadow(.drop(color: green, radius: 0, x: 10)).shadow(.inner(color: blue, radius: 0, x: 5))
        try expect(pixels(Rectangle().fill(style).frame(width: 20, height: 20), (42, 30), (55, 30), (65, 30)),
                   [[0, 0, 255, 255], [255, 0, 0, 255], [0, 255, 0, 255]])
    }

    @Test func textAndSymbolsHaveTheShadowsOfTheirStyle() throws {
        let style = red.shadow(.drop(color: blue, radius: 0, x: 30))
        expect(try pixels(Text("█").font(.system(size: 30)).foregroundStyle(style), (50, 30), (80, 30)),
                       [[255, 0, 0, 255], [0, 0, 255, 255]])
        expect(try pixels(Image(systemName: "square.fill").font(.system(size: 30)).foregroundStyle(style), (50, 30), (80, 30)),
                       [[255, 0, 0, 255], [0, 0, 255, 255]])
    }
}
#endif
