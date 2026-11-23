import Testing
import SAGCore
import SAGUI

@Suite("SAGUINavigationTests")
struct SAGUINavigationTests {
    @Test
    @MainActor
    func testNavigationSplitViewTwoColumns() {
        let splitView = NavigationSplitView {
            Text("Sidebar")
        } detail: {
            Text("Detail")
        }
        _ = splitView
    }

    @Test
    @MainActor
    func testNavigationSplitViewThreeColumns() {
        let splitView = NavigationSplitView {
            Text("Sidebar")
        } content: {
            Text("List")
        } detail: {
            Text("Detail")
        }
        _ = splitView
    }

    @Test
    @MainActor
    func testToolbarAndItems() {
        let view = Text("Main Content")
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Done") {}
                }
                ToolbarItemGroup(placement: .cancellationAction) {
                    Button("Cancel") {}
                }
            }

        _ = view
    }
}
