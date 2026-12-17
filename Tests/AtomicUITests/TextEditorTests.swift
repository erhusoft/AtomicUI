#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Editor: View {
    @State var text: String

    var body: some View {
        VStack(spacing: 4) {
            Text("length \(text.count), lines \(text.split(separator: "\n", omittingEmptySubsequences: false).count)")
            TextEditor(text: $text)
                .onSubmit {}
        }
    }
}

@MainActor @Suite(.serialized) struct TextEditorTests {
    private func screen(_ text: String) -> Screen<Editor> {
        Screen(Editor(text: text), width: 240, height: 200)
    }

    private func send<V: View>(_ selector: Selector, to screen: Screen<V>) {
        screen.hosting.doCommand(by: selector)
        screen.settle()
    }

    private func type<V: View>(_ string: String, in screen: Screen<V>) {
        screen.hosting.insertText(string, replacementRange: NSRange(location: NSNotFound, length: 0))
        screen.settle()
    }

    private func press<V: View>(_ screen: Screen<V>, _ x: Double, _ y: Double) {
        screen.click(x: x, y: y)
    }

    @Test func returnStartsANewLine() throws {
        let screen = screen("first")
        try screen.click("first")
        send(#selector(NSResponder.moveToEndOfDocument(_:)), to: screen)
        send(#selector(NSResponder.insertNewline(_:)), to: screen)
        type("second", in: screen)
        #expect(screen.strings.contains("first") && screen.strings.contains("second"))
        #expect(screen.strings.contains("length 12, lines 2"))
    }

    @Test func theArrowsMoveBetweenLines() throws {
        let screen = screen("alpha\nbeta\ngamma")
        try screen.click("beta")
        send(#selector(NSResponder.moveToBeginningOfLine(_:)), to: screen)
        send(#selector(NSResponder.moveUp(_:)), to: screen)
        type("1", in: screen)
        #expect(screen.strings.contains("1alpha"))
        send(#selector(NSResponder.moveDown(_:)), to: screen)
        send(#selector(NSResponder.moveDown(_:)), to: screen)
        send(#selector(NSResponder.moveToEndOfLine(_:)), to: screen)
        type("2", in: screen)
        #expect(screen.strings.contains("gamma2"))
        send(#selector(NSResponder.moveToBeginningOfDocument(_:)), to: screen)
        type("0", in: screen)
        #expect(screen.strings.contains("01alpha"))
    }

    @Test func longLinesWrap() throws {
        let screen = screen(String(repeating: "word ", count: 20))
        let lines = screen.texts.filter { $0.string.hasPrefix("word") }
        #expect(lines.count >= 3)
        #expect(Set(lines.map(\.y)).count == lines.count)
    }

    @Test func draggingAcrossLinesSelectsThem() throws {
        let screen = screen("alpha\nbeta\ngamma")
        let first = try #require(screen.texts.first { $0.string == "alpha" })
        let last = try #require(screen.texts.first { $0.string == "gamma" })
        let host = screen.hosting.graphHost
        _ = host?.send(.down(LayoutPoint(x: first.x, y: first.y + 4), time: 0))
        screen.settle()
        _ = host?.send(.move(LayoutPoint(x: last.x + 200, y: last.y + 4), time: 0.1))
        _ = host?.send(.up(LayoutPoint(x: last.x + 200, y: last.y + 4), time: 0.2))
        screen.settle()
        #expect(screen.hosting.graphHost?.selectedText() == "alpha\nbeta\ngamma")
        type("z", in: screen)
        #expect(screen.strings.contains("length 1, lines 1"))
    }

    @Test func theCursorStaysInSightAndTheWheelScrolls() throws {
        let screen = screen((1...30).map { "row \($0)" }.joined(separator: "\n"))
        #expect(screen.strings.contains("row 1") && !screen.strings.contains("row 30"))
        screen.scroll(y: -2000, at: (120, 100))
        #expect(screen.strings.contains("row 30") && !screen.strings.contains("row 1"))
        screen.scroll(y: 2000, at: (120, 100))
        try screen.click("row 2")
        send(#selector(NSResponder.moveToEndOfDocument(_:)), to: screen)
        #expect(screen.strings.contains("row 30"))
        send(#selector(NSResponder.moveToBeginningOfDocument(_:)), to: screen)
        #expect(screen.strings.contains("row 1"))
    }
}
#endif
