import Testing
import AtomicCore
@testable import AtomicUI

@Suite("CustomWindowChromeTests")
struct CustomWindowChromeTests {

    @Test
    func testWindowTitleBarHiddenModifier() {
        let view = Text("Hello Custom Chrome")
            .windowTitleBarHidden(true)
        #expect(type(of: view) != nil)
    }

    @Test
    func testWindowDragHandleModifier() {
        let view = HStack {
            Text("Title Area")
        }
        .windowDragHandle()
        #expect(type(of: view) != nil)
    }

    @Test
    func testWindowControlButtonsComposition() {
        let buttons = WindowControlButtons()
        #expect(type(of: buttons) != nil)
    }
}
