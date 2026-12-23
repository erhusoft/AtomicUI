#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI

@MainActor @Suite struct MainThreadLayerTests {
    @Test func aLayerThatIsPutInAgainKeepsItsClass() throws {
        let outer = CALayer(), inner = CALayer()
        MainThreadLayer.convert(outer)
        outer.insertSublayer(inner, at: 0)
        let made = try #require(object_getClass(inner))
        #expect(NSStringFromClass(made) == "AtomicMainThread_CALayer")
        for _ in 0..<3 {
            inner.removeFromSuperlayer()
            outer.insertSublayer(inner, at: 0)
            MainThreadLayer.convert(outer)
        }
        #expect(object_getClass(inner) === made && object_getClass(outer) === made)
        #expect(!inner.drawsAsynchronously && inner.contentsFormat == .RGBA8Uint)
    }
}
#endif
