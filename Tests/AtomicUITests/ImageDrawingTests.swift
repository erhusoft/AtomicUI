#if canImport(AppKit)
import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@Suite(.serialized)
@MainActor
struct ImageDrawingTests {
    /// The colors found in a 100 by 100 rendering of the view.
    @MainActor
    private func pixels<V: View>(_ view: V) throws -> [NSColor] {
        let hosting = NSHostingView(rootView: view)
        hosting.appearance = NSAppearance(named: .aqua)
        hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 100)
        hosting.layout()
        let bitmap = try #require(hosting.bitmapImageRepForCachingDisplay(in: hosting.bounds))
        hosting.cacheDisplay(in: hosting.bounds, to: bitmap)
        return (0..<bitmap.pixelsWide).flatMap { x in
            (0..<bitmap.pixelsHigh).compactMap { y in bitmap.colorAt(x: x, y: y) }
        }
    }

    private func isRed(_ color: NSColor) -> Bool {
        color.alphaComponent > 0.5 && color.redComponent > 0.7 && color.greenComponent < 0.35
    }

    @MainActor
    @Test func aNamedImageIsDrawn() throws {
        let red = NSImage(size: NSSize(width: 20, height: 20), flipped: false) { rect in
            NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1).setFill()
            rect.fill()
            return true
        }
        #expect(red.setName("atomic-test-red"))
        defer { red.setName(nil) }
        #expect(try pixels(Image("atomic-test-red")).contains(where: isRed))
    }

    @MainActor
    @Test func aSystemSymbolIsDrawnInItsColor() throws {
        let symbol = Image(systemName: "star.fill").font(.system(size: 40))
            .foregroundColor(Color(red: 1, green: 0, blue: 0))
        #expect(try pixels(symbol).contains(where: isRed))
    }

    @MainActor
    @Test func aMissingImageDrawsNothing() throws {
        #expect(try !pixels(Image("atomic-test-missing")).contains(where: isRed))
    }
}
#endif
