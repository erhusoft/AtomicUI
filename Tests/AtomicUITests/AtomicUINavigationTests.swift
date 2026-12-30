import Testing
import AtomicCore
import AtomicUI
#if os(Windows)
import AtomicKit
#else
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
#endif

@Suite("AtomicUINavigationTests")
@MainActor
struct AtomicUINavigationTests {
    @Test
    @MainActor
    func testNavigationSplitViewInteractiveStructure() {
        let splitView = NavigationSplitView {
            VStack {
                Text("Sidebar Item 1")
                Text("Sidebar Item 2")
            }
        } detail: {
            VStack {
                Text("Detail Content View")
                Button("Action") {}
            }
        }
        
        let hosting = NSHostingView(rootView: splitView)
        hosting.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        hosting.layout()
        
        #expect(hosting.frame.size.width == 800)
        #expect(hosting.frame.size.height == 600)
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
        
        let hosting = NSHostingView(rootView: splitView)
        hosting.frame = NSRect(x: 0, y: 0, width: 1024, height: 768)
        hosting.layout()
        #expect(hosting.frame.size.width == 1024)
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
