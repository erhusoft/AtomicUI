#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// How a hosted view keeps out of the title bar of its window, as `SwiftUI.NSHostingView` does.
@MainActor @Suite(.serialized) struct WindowSafeAreaTests {
    private final class Heard: @unchecked Sendable {
        var insets = EdgeInsets()
        var frame = CGRect.zero
    }

    private func window(_ mask: AppKit.NSWindow.StyleMask) -> AppKit.NSWindow {
        let window = AppKit.NSWindow(contentRect: NSRect(x: 0, y: 0, width: 300, height: 200), styleMask: mask,
                                     backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        return window
    }

    private func host(_ view: some View, in window: AppKit.NSWindow) -> AtomicUI.NSHostingView<AnyView> {
        let hosting = AtomicUI.NSHostingView(rootView: AnyView(view))
        hosting.sizingOptions = [.intrinsicContentSize]
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        for _ in 0..<3 { hosting.layout() }
        return hosting
    }

    private func reading(_ heard: Heard) -> some View {
        Color.red
            .onGeometryChange(for: EdgeInsets.self) { $0.safeAreaInsets } action: { heard.insets = $0 }
            .onGeometryChange(for: CGRect.self) { $0.frame(in: .global) } action: { heard.frame = $0 }
    }

    @Test func contentStartsBelowTheTitleBarOfAFullSizeWindow() {
        let window = window([.titled, .fullSizeContentView]), heard = Heard()
        let hosting = host(reading(heard), in: window)
        let bar = hosting.safeAreaInsets.top
        #expect(bar > 0)
        #expect(heard.insets.top == bar)
        #expect(heard.frame == CGRect(x: 0, y: bar, width: 300, height: 200 - bar))
    }

    @Test func contentFillsAWindowWhoseBarIsApart() {
        let window = window([.titled]), heard = Heard()
        _ = host(reading(heard), in: window)
        #expect(heard.insets == EdgeInsets())
        // The coordinates of the window begin at its top edge, that of the title bar.
        let bar = window.frame.height - window.contentLayoutRect.height
        #expect(heard.frame == CGRect(x: 0, y: bar, width: 300, height: 200))
    }

    @Test func noRegionsLetItBehindTheTitleBar() {
        let window = window([.titled, .fullSizeContentView]), heard = Heard()
        let hosting = host(reading(heard), in: window)
        hosting.safeAreaRegions = []
        for _ in 0..<3 { hosting.layout() }
        #expect(heard.insets == EdgeInsets())
        #expect(heard.frame.minY == 0 && heard.frame.height == 200)
    }

    @Test func theFittingSizeIncludesTheTitleBar() {
        let window = window([.titled, .fullSizeContentView])
        let hosting = host(Color.red.frame(width: 120, height: 50), in: window)
        #expect(hosting.fittingSize == NSSize(width: 120, height: 50 + hosting.safeAreaInsets.top))
    }
}
#endif
