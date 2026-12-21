import Testing
import AtomicCore
@testable import AtomicUI

@Suite("CustomWindowChromeTests")
@MainActor
struct CustomWindowChromeTests {

    @Test
    func testWindowTitleBarHiddenModifier() {
        let view = Text("Hello Custom Chrome")
            .windowTitleBarHidden(true)
        _ = type(of: view)
    }

    @Test
    func testWindowDragHandleModifier() {
        let view = HStack {
            Text("Title Area")
        }
        .windowDragHandle()
        _ = type(of: view)
    }

    @Test
    func testWindowControlButtonsComposition() {
        let buttons = WindowControlButtons()
        _ = type(of: buttons)
    }
}
