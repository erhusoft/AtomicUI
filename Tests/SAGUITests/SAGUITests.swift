import Testing
@testable import SAGUI

@Suite("SAGUITests")
struct SAGUITests {
    /// The package builds and links SAGCore through the relative path dependency.
    @Test
    func linksTheCoreModule() {
        #expect(SAGUI.core == "SAGCore")
    }
}
