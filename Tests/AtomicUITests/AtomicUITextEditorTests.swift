import Testing
import AtomicCore
import AtomicUI

@Suite("AtomicUITextEditorTests")
@MainActor
struct AtomicUITextEditorTests {
    @Test
    @MainActor
    func testTextEditorInitializationAndStyles() {
        var text = "Sample text content"
        let binding = Binding<String>(get: { text }, set: { text = $0 })

        let editor = TextEditor(text: binding)
            .textEditorStyle(PlainTextEditorStyle())

        _ = editor
    }
}
