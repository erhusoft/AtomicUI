#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct EmbeddedTwoColumn: View {
    @State var visibility: NavigationSplitViewVisibility = .all

    var body: some View {
        NavigationSplitView(columnVisibility: $visibility) {
            Text("SidebarText")
        } detail: {
            Text("DetailText")
        }
    }
}

private struct EmbeddedThreeColumn: View {
    let visibility: NavigationSplitViewVisibility

    var body: some View {
        NavigationSplitView(columnVisibility: .constant(visibility)) {
            Text("ColSidebar")
        } content: {
            Text("ColContent")
        } detail: {
            Text("ColDetail")
        }
    }
}

@MainActor @Suite(.serialized) struct NavigationSplitViewModeTests {
    @Test func regularWindowGroupKeepsStandardFullWidthTitlebar() {
        let scene = WindowGroup("Plain") {
            Text("Hello")
        }
        let window = scene.makeNativeWindow()
        #expect(!window.styleMask.contains(.fullSizeContentView))
        #expect(!window.titlebarAppearsTransparent)
        #expect(window.titleVisibility == .visible)
    }

    @Test func sceneRootNavigationSplitViewConfiguresSplitTitlebar() {
        let scene = WindowGroup("Split") {
            NavigationSplitView {
                Text("RootSidebar")
            } detail: {
                Text("RootDetail")
            }
        }
        let window = scene.makeNativeWindow()
        #expect(window.styleMask.contains(.fullSizeContentView))
        #expect(window.titlebarAppearsTransparent)
        // The title stays hidden so it does not cover the sidebar's toggle button; the toolbar style stays automatic.
        #expect(window.titleVisibility == .hidden)
        #expect(window.toolbarStyle == .automatic)
    }

    @Test func embeddedSplitViewDoesNotAddTitlebarOffsetOrPhantomColumn() throws {
        let screen = Screen(EmbeddedTwoColumn(), width: 600, height: 300)
        let sidebar = try #require(screen.texts.first { $0.string == "SidebarText" })
        let detail = try #require(screen.texts.first { $0.string == "DetailText" })

        // Embedded split view starts near y=0 (no 38pt traffic-light inset) and has no sidebar.left titlebar toggle.
        #expect(sidebar.y < 20)
        #expect(detail.y < 20)
        let sidebarToggleCount = screen.hosting.presentedItems.filter {
            if case .symbol("sidebar.left", _, _, _, _, _, _)? = $0.content { return true }
            return false
        }.count
        #expect(sidebarToggleCount == 0)

        // Two-column mode places detail right after the 200pt sidebar + 1pt divider (no phantom 260pt middle column).
        #expect(detail.x >= 200 && detail.x < 220)
    }

    @Test func sceneRootSplitViewAddsTitlebarInsetAndPreventsNestedSplitFromClaimingIt() throws {
        let root = NavigationSplitView {
            Text("OuterSidebar")
        } detail: {
            NavigationSplitView {
                Text("InnerSidebar")
            } detail: {
                Text("InnerDetail")
            }
        }
        .environment(\._isSceneRoot, true)

        let screen = Screen(root, width: 700, height: 360)
        let outerSidebar = try #require(screen.texts.first { $0.string == "OuterSidebar" })
        // Scene-root sidebar clears the 38pt titlebar region.
        #expect(outerSidebar.y >= 38)

        // Only the outer scene-root split view emits a sidebar toggle; the nested one is embedded.
        let toggleCount = screen.hosting.presentedItems.filter {
            if case .symbol("sidebar.left", _, _, _, _, _, _)? = $0.content { return true }
            return false
        }.count
        #expect(toggleCount == 1)
    }

    @Test func columnVisibilityControlsVisibleColumns() {
        let all = Screen(EmbeddedThreeColumn(visibility: .all), width: 760, height: 300)
        #expect(all.strings.contains("ColSidebar"))
        #expect(all.strings.contains("ColContent"))
        #expect(all.strings.contains("ColDetail"))

        let doubleCol = Screen(EmbeddedThreeColumn(visibility: .doubleColumn), width: 760, height: 300)
        #expect(!doubleCol.strings.contains("ColSidebar"))
        #expect(doubleCol.strings.contains("ColContent"))
        #expect(doubleCol.strings.contains("ColDetail"))

        let detailOnly = Screen(EmbeddedThreeColumn(visibility: .detailOnly), width: 760, height: 300)
        #expect(!detailOnly.strings.contains("ColSidebar"))
        #expect(!detailOnly.strings.contains("ColContent"))
        #expect(detailOnly.strings.contains("ColDetail"))
    }

    @Test func sceneRootSplitViewTracksDynamicWindowTitlebarHeight() throws {
        // Without a toolbar, NSWindow's titlebar inset is ~28pt (much shorter than unified toolbar's 52pt).
        let plainSplit = WindowGroup("NoToolbar") {
            NavigationSplitView {
                Text("SidebarNoToolbar")
            } detail: {
                Text("DetailNoToolbar")
            }
        }
        let plainWindow = plainSplit.makeNativeWindow()
        let expectedPlainInset = Double(plainWindow.contentView!.bounds.height - plainWindow.contentLayoutRect.height)
        #expect(expectedPlainInset >= 24 && expectedPlainInset <= 36)

        // With a toolbar, NSWindow's unified toolbar inset grows to ~52pt, and compact shrinks it.
        let toolbarSplit = WindowGroup("WithToolbar") {
            NavigationSplitView {
                Text("SidebarWithToolbar")
            } detail: {
                Text("DetailWithToolbar")
            }
            .toolbar {
                ToolbarItem(placement: .primaryAction) {
                    Button("Action") {}
                }
            }
        }
        let toolbarWindow = toolbarSplit.makeNativeWindow()
        // The window keeps the automatic style, whose height follows the window's width.
        #expect(toolbarWindow.toolbarStyle == .automatic)
        let automaticInset = Double(toolbarWindow.contentView!.bounds.height - toolbarWindow.contentLayoutRect.height)
        #expect(automaticInset > expectedPlainInset)

        toolbarWindow.toolbarStyle = .unified
        toolbarWindow.contentView?.layout()
        let unifiedInset = Double(toolbarWindow.contentView!.bounds.height - toolbarWindow.contentLayoutRect.height)
        #expect(unifiedInset >= automaticInset)

        toolbarWindow.toolbarStyle = .unifiedCompact
        toolbarWindow.contentView?.layout()
        let compactInset = Double(toolbarWindow.contentView!.bounds.height - toolbarWindow.contentLayoutRect.height)
        #expect(compactInset < unifiedInset)
    }
}
#endif
