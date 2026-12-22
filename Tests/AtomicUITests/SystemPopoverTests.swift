#if os(macOS)
import AppKit
import Testing
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

/// The popover on macOS is the system's: attached to its view with the system's arrow, closed by a press elsewhere.
@MainActor struct SystemPopoverTests {
    private struct Panel: View {
        var body: some View {
            VStack(alignment: .leading) {
                Text("Details inside the popover")
                Text("Second line")
            }
            .frame(width: 260, height: 120)
        }
    }

    /// A window with a button-sized anchor view in it, as the presenting view leaves behind itself.
    private func makeWindow() -> (NSWindow, _PopoverAnchorView) {
        let window = NSWindow(contentRect: NSRect(x: 200, y: 200, width: 340, height: 240),
                              styleMask: [.titled], backing: .buffered, defer: false)
        window.isReleasedWhenClosed = false
        let content = AppKit.NSView(frame: NSRect(x: 0, y: 0, width: 340, height: 240))
        window.contentView = content
        let anchor = _PopoverAnchorView(frame: NSRect(x: 40, y: 180, width: 60, height: 24))
        content.addSubview(anchor)
        window.orderFrontRegardless()
        return (window, anchor)
    }

    @Test func thePopoverIsShownByTheSystemAttachedToTheViewAndReportsItsClosing() async throws {
        let (window, anchor) = makeWindow()
        let isPresented = Binding(get: { Self.shown }, set: { Self.shown = $0 })
        anchor.isPresented = isPresented
        let coordinator = anchor.coordinator
        coordinator.attach(to: anchor)
        let popover = coordinator.popover

        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.zero), edge: nil, isDark: false))
        #expect(!popover.isShown, "nothing is shown while the binding is false")

        Self.shown = true
        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.zero), edge: nil, isDark: false))
        try await Task.sleep(for: .milliseconds(300))
        #expect(popover.isShown)
        // The panel's own size plus its padding; the system draws the arrow around it.
        #expect(popover.contentSize.width >= 284)
        #expect(popover.contentSize.height >= 144)
        #expect(popover.behavior == .transient, "a press anywhere else closes it")

        // The system closing the popover, as it does when pressed elsewhere, turns the binding off.
        popover.close()
        // The system closes it with an animation, and says so when it has finished.
        for _ in 0..<40 where popover.isShown { try await Task.sleep(for: .milliseconds(100)) }
        #expect(Self.shown == false)
        #expect(!popover.isShown)

        // Turning the binding off closes it from the inside too, as its Done button does.
        Self.shown = true
        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.zero), edge: nil, isDark: false))
        try await Task.sleep(for: .milliseconds(300))
        #expect(popover.isShown)
        Self.shown = false
        coordinator.update(_SystemPopover(isPresented: isPresented, panel: { Panel() }, anchor: .rect(.zero), edge: nil, isDark: false))
        for _ in 0..<40 where popover.isShown { try await Task.sleep(for: .milliseconds(100)) }
        #expect(!popover.isShown)
        window.close()
    }

    private static var shown = false
}
#endif
