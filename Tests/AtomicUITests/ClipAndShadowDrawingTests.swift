#if canImport(AppKit)
import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@Suite(.serialized)
@MainActor
struct ClipAndShadowDrawingTests {
    /// The color at a point of a 100 by 100 rendering of the view, which is centred in it.
    @MainActor
    private func color<V: View>(of view: V, _ x: Int, _ y: Int, inWindow: Bool = false) throws -> NSColor {
        let hosting = NSHostingView(rootView: view)
        hosting.appearance = NSAppearance(named: .aqua)
        hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        let window = NSWindow(contentRect: hosting.frame, styleMask: [.titled], backing: .buffered, defer: false)
        if inWindow {
            window.contentView = hosting
        }
        hosting.layout()
        let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        let scale = bitmap.pixelsWide / 100
        return try #require(bitmap.colorAt(x: x * scale, y: y * scale))
    }

    private func isRed(_ color: NSColor) -> Bool {
        color.alphaComponent > 0.5 && color.redComponent > 0.7 && color.greenComponent < 0.35
    }

    private func isBlue(_ color: NSColor) -> Bool {
        color.alphaComponent > 0.5 && color.blueComponent > 0.7 && color.redComponent < 0.35
    }

    private let square = Color(red: 1, green: 0, blue: 0).frame(width: 40, height: 40)

    @MainActor
    @Test func aCircleCutsTheCornersOff() throws {
        // The square covers 30 to 70.
        #expect(try isRed(color(of: square, 32, 32)))
        #expect(try !isRed(color(of: square.clipShape(Circle()), 32, 32)))
        #expect(try isRed(color(of: square.clipShape(Circle()), 50, 50)))
    }

    @MainActor
    @Test func clippingDoesNotReachTheViewsAfterIt() throws {
        let view = VStack(spacing: 0) {
            square.clipShape(Circle())
            square
        }
        #expect(try isRed(color(of: view, 32, 52)))
    }

    @MainActor
    @Test func theShadowOfClippedContentIsNotCutOff() throws {
        let view = square.cornerRadius(8)
            .shadow(color: Color(red: 0, green: 0, blue: 1), radius: 0, x: 0, y: 20)
        #expect(try isBlue(color(of: view, 50, 80)))
    }

    @MainActor
    @Test(arguments: [false, true]) func aShadowFallsWhereItsOffsetPoints(inWindow: Bool) throws {
        let view = square.shadow(color: Color(red: 0, green: 0, blue: 1), radius: 0, x: 0, y: 20)
        #expect(try isRed(color(of: view, 50, 50, inWindow: inWindow)))
        #expect(try isBlue(color(of: view, 50, 80, inWindow: inWindow)))
        #expect(try !isBlue(color(of: view, 50, 20, inWindow: inWindow)))
    }
}
#endif
