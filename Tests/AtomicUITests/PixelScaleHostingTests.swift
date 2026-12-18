#if os(macOS)
import Testing
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct PixelScaleHostingTests {
    @Test func theViewsAreToldThePixelsOfTheirWindow() throws {
        let hosting = NSHostingView(rootView: Text("Activar"))
        let window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 200, height: 60), styleMask: [.borderless],
                              backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.contentView = hosting
        hosting.layout()
        let scale = try #require(hosting.graphHost).data.environment.value.displayScale
        #expect(scale == Double(window.backingScaleFactor))
        // The text is as wide as whole pixels of that scale.
        let output = try #require(hosting.currentDisplayListOutput)
        let list = try #require(hosting.graphHost?.readWeakRootOutput(output))
        let text = try #require(list.items.first { if case .text? = $0.content { true } else { false } })
        #expect((text.size.width * scale).rounded() == text.size.width * scale)
        #expect((text.size.height * scale).rounded() == text.size.height * scale)
    }
}
#endif
