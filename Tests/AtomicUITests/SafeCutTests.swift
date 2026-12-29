#if os(macOS)
import Testing
@_spi(Host) import AtomicCore
@testable import AtomicUI

@MainActor @Suite struct SafeCutTests {
    private final class StubKeyboardView: _KeyboardInputView {
        var delivered: [TextInputEvent] = []
        var currentSelection: String? = "selected"
        var editable = true

        override var hasKeyboard: Bool { true }
        override var canEditText: Bool { editable }
        override func selectedText() -> String? { currentSelection }
        override func deliver(_ input: TextInputEvent) { delivered.append(input) }
    }

    @Test func cutDoesNotDeleteSelectionWhenPasteboardWriteFails() {
        let view = StubKeyboardView()
        var copied: [String] = []
        view.writePasteboardString = { text in
            copied.append(text)
            return false
        }

        view.cut(nil)

        #expect(copied == ["selected"])
        #expect(view.delivered.isEmpty)
    }

    @Test func cutDeletesSelectionWhenPasteboardWriteSucceeds() {
        let view = StubKeyboardView()
        var copied: [String] = []
        view.writePasteboardString = { text in
            copied.append(text)
            return true
        }

        view.cut(nil)

        #expect(copied == ["selected"])
        #expect(view.delivered == [.deleteBackward])
    }
}
#endif
