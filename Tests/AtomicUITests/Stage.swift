#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// A view in a window of its own that hears real clicks and keys.
@MainActor final class Stage {
    let window: AppKit.NSWindow
    let hosting: AtomicUI.NSHostingView<AnyView>

    init(_ view: some View, width: Double = 300, height: Double = 260, isShown: Bool = false) {
        window = AppKit.NSWindow(contentRect: NSRect(x: 0, y: 0, width: width, height: height),
                                 styleMask: [.titled, .closable], backing: .buffered, defer: !isShown)
        window.isReleasedWhenClosed = false
        hosting = AtomicUI.NSHostingView(rootView: AnyView(view))
        hosting.sizingOptions = []
        window.contentView = hosting
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        if isShown { window.orderBack(nil) }
        settle()
    }

    /// Lets what was asked for happen, as the window does in its next frames.
    func settle() {
        for _ in 0..<3 { hosting.layout() }
    }

    /// Lets time go by until something is so, at most for two seconds.
    func wait(until isDone: () -> Bool) async throws {
        for _ in 0..<100 where !isDone() {
            try await Task.sleep(for: .milliseconds(20))
            settle()
        }
    }

    static func strings(of hosting: AtomicUI.NSHostingView<AnyView>) -> [String] {
        hosting.presentedItems.compactMap { if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { string } else { nil } }
    }

    var strings: [String] { Self.strings(of: hosting) }

    func click(_ string: String) throws {
        let item = try #require(hosting.presentedItems.last {
            if case .text(string, _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        })
        try click(x: item.frame.x + item.size.width / 2, y: item.frame.y + item.size.height / 2)
    }

    func click(x: Double, y: Double) throws {
        let place = hosting.convert(NSPoint(x: x, y: y), to: nil)
        for type in [NSEvent.EventType.leftMouseDown, .leftMouseUp] {
            let event = try #require(NSEvent.mouseEvent(
                with: type, location: place, modifierFlags: [], timestamp: 0, windowNumber: window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1))
            if type == .leftMouseDown { hosting.mouseDown(with: event) } else { hosting.mouseUp(with: event) }
        }
        settle()
    }

    private static let codes: [Character: UInt16] = [
        "\t": 48, "\r": 36, "\u{1b}": 53, "\u{7f}": 51, KeyEquivalent.downArrow.character: 125, KeyEquivalent.upArrow.character: 126,
    ]

    func type(_ characters: String, _ flags: NSEvent.ModifierFlags = []) throws {
        for character in characters {
            let event = try #require(NSEvent.keyEvent(
                with: .keyDown, location: .zero, modifierFlags: flags, timestamp: 0, windowNumber: window.windowNumber,
                context: nil, characters: String(character), charactersIgnoringModifiers: String(character),
                isARepeat: false, keyCode: Self.codes[character] ?? 0))
            hosting.keyDown(with: event)
            settle()
        }
    }

    func press(_ key: KeyEquivalent) throws { try type(String(key.character)) }

    /// What the panel under a field shows, if there is one.
    var suggestions: [String]? { panel.map { Self.strings(of: $0) } }

    var panel: AtomicUI.NSHostingView<AnyView>? {
        func hosted(_ view: AppKit.NSView) -> AtomicUI.NSHostingView<AnyView>? {
            view as? AtomicUI.NSHostingView<AnyView> ?? view.subviews.lazy.compactMap(hosted).first
        }
        guard let child = window.childWindows?.first(where: \.isVisible) else { return nil }
        return child.contentView.flatMap(hosted)
    }

    func close() {
        window.childWindows?.forEach { $0.orderOut(nil) }
        window.close()
    }
}
#endif
