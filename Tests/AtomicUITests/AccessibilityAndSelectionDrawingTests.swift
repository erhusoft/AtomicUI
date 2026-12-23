#if os(macOS)
import AppKit
import Testing
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor
private struct AccessibleWindow<Content: View> {
    let window: NSWindow
    let hosting: NSHostingView<Content>

    init(_ view: Content) {
        window = NSWindow(contentRect: NSRect(x: 0, y: 0, width: 220, height: 140),
                          styleMask: [.titled], backing: .buffered, defer: true)
        hosting = NSHostingView(rootView: view)
        window.contentView = hosting
        hosting.layout()
        hosting.layout()
    }

    var labels: [String] {
        (hosting.accessibilityChildren() as? [NSAccessibilityElement] ?? []).compactMap { $0.accessibilityValue() as? String }
    }
}

@MainActor @Suite(.serialized) struct AccessibilityAndSelectionDrawingTests {
    @Test func accessibilityLabelNamesTheElementWithoutChangingTheTextItDraws() {
        let screen = AccessibleWindow(Text("Visual").accessibilityLabel("Spoken"))
        #expect(screen.labels == ["Spoken"])
        #expect(screen.hosting.presentedItems.contains {
            if case .text("Visual", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        })
    }

    @Test func accessibilityHiddenOmitsTheSubtreeButStillDrawsIt() {
        let screen = AccessibleWindow(VStack {
            Text("Public")
            VStack { Text("Private").accessibilityLabel("Hidden label") }
                .accessibilityHidden(true)
        })
        #expect(screen.labels == ["Public"])
        #expect(screen.hosting.presentedItems.contains {
            if case .text("Private", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        })
    }

    @Test func inheritedTextSelectionCopiesTextButDoesNotPermitEditing() throws {
        let screen = Screen(VStack {
            Text("Selectable words")
            Text("Normal").textSelection(.disabled)
        }.textSelection(.enabled))
        try screen.click("Selectable words")
        screen.hosting.selectAll(nil)
        screen.settle()
        #expect(screen.hosting.graphHost?.selectedText() == "Selectable words")
        _ = screen.hosting.graphHost?.send(TextInputEvent.insert("Changed"))
        screen.settle()
        #expect(screen.strings == ["Selectable words", "Normal"])
        try screen.click("Normal")
        screen.hosting.selectAll(nil)
        screen.settle()
        #expect(screen.hosting.graphHost?.selectedText() == nil)
    }
}
#endif
