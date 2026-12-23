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
        // The title is that of the window, after the divider of the sidebar.
        #expect(window.titleVisibility == .visible)
        #expect(window.toolbarStyle == .unified)
    }

    @Test func embeddedSplitViewDoesNotAddTitlebarOffsetOrPhantomColumn() throws {
        let screen = Screen(EmbeddedTwoColumn(), width: 600, height: 300)
        let sidebar = try #require(screen.texts.first { $0.string == "SidebarText" })
        let detail = try #require(screen.texts.first { $0.string == "DetailText" })

        // Its panes start at the top (no 38pt traffic-light inset), so what they hold is in the middle of the height,
        // and there is no sidebar.left titlebar toggle.
        #expect(sidebar.y == 142)
        #expect(detail.y == 142)
        let sidebarToggleCount = screen.hosting.presentedItems.filter {
            if case .symbol("sidebar.left", _, _, _, _, _, _)? = $0.content { return true }
            return false
        }.count
        #expect(sidebarToggleCount == 0)

        // The detail has all that is left after the 140pt sidebar and its divider (no phantom middle column).
        #expect(detail.x > 320 && detail.x < 370)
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

        // The button of the sidebar is in the toolbar of the window, not among the views.
        let toggleCount = screen.hosting.presentedItems.filter {
            if case .symbol("sidebar.left", _, _, _, _, _, _)? = $0.content { return true }
            return false
        }.count
        #expect(toggleCount == 0)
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
        // A split view always has a toolbar, with the button of its sidebar.
        let plainSplit = WindowGroup("NoToolbar") {
            NavigationSplitView {
                Text("SidebarNoToolbar")
            } detail: {
                Text("DetailNoToolbar")
            }
        }
        let plainWindow = plainSplit.makeNativeWindow()
        let expectedPlainInset = Double(plainWindow.contentView!.bounds.height - plainWindow.contentLayoutRect.height)
        #expect(expectedPlainInset == 52)

        // More items leave it as high as it was, and the compact style makes it lower.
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
        let unifiedInset = Double(toolbarWindow.contentView!.bounds.height - toolbarWindow.contentLayoutRect.height)
        #expect(unifiedInset == expectedPlainInset)

        toolbarWindow.toolbarStyle = .unifiedCompact
        toolbarWindow.contentView?.layout()
        let compactInset = Double(toolbarWindow.contentView!.bounds.height - toolbarWindow.contentLayoutRect.height)
        #expect(compactInset < unifiedInset)
    }
}
#endif
