#if os(macOS)
import AppKit
import Observation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct HalfPlusTwentyDetent: CustomPresentationDetent {
    static func height(in context: PresentationDetent.Context) -> CGFloat? {
        context.maxDetentValue * 0.5 + 20
    }
}

@MainActor @Suite(.serialized) struct ScenesToolbarAndCustomizationTests {
    @Test func windowGroupUsesItsInitialSizeForTheHostedContent() {
        let window = WindowGroup("Window geometry") { Color.clear }.makeNativeWindow()
        window.isReleasedWhenClosed = false
        defer { window.close() }
        #expect(window.contentView?.bounds.size.width == 900)
        #expect(window.contentView?.bounds.size.height == 422)
    }

    private final class Shown: ObservableObject { @Published var size: Double? }
    private struct Sized: View {
        @ObservedObject var shown: Shown
        var body: some View {
            if let size = shown.size { Color.red.frame(width: size, height: size) }
        }
    }

    @Test func aWindowOfTheSizeOfItsContentFollowsIt() async throws {
        let shown = Shown()
        let entry = try #require(WindowGroup("Follows") { Sized(shown: shown) }
            .windowResizability(.contentSize)._sceneEntries().first)
        let window = try #require(entry.makeWindow()?.window)
        let native = window.ensureNativeAppKitWindow()
        window.isReleasedWhenClosed = false
        defer { window.close() }
        for size in [200.0, 320] {
            shown.size = size
            for _ in 0..<40 where native.contentLayoutRect.width != size {
                native.contentView?.layoutSubtreeIfNeeded()
                try await Task.sleep(for: .milliseconds(25))
            }
            #expect(native.contentLayoutRect.size == NSSize(width: size, height: size))
            #expect(!native.styleMask.contains(.resizable))
        }
    }

    @Test func toolbarPlacementsSeparateLeadingPrincipalAndTrailing() {
        let scene = WindowGroup("Toolbar") {
            Text("Body")
                .toolbar {
                    ToolbarItem(placement: .navigation) { Button("Back") {} }
                    ToolbarItem(placement: .principal) { Text("CenterTitle") }
                    ToolbarItem(placement: .primaryAction) { Button("Save") {} }
                }
        }
        let window = scene.makeNativeWindow()
        let items = window.toolbar?.items ?? []
        // The principal item, in the middle of the window, and the others after a space; the one that goes back is put
        // before the title by the window.
        #expect(items.map(\.itemIdentifier.rawValue)
                == ["atomic.toolbar.1", "NSToolbarFlexibleSpaceItem", "atomic.toolbar.0", "atomic.toolbar.2"])
        #expect(items.map(\.isNavigational) == [false, false, true, false])
        #expect(window.toolbar?.centeredItemIdentifiers.map(\.rawValue) == ["atomic.toolbar.1"])
    }

    @Test func settingsSceneRegistersWithoutAutoOpeningAndSettingsLinkOpensSingleWindow() throws {
        _SettingsWindowManager.shared.reset()
        defer { _SettingsWindowManager.shared.reset() }

        let settings = Settings {
            Text("Preferences Body")
        }
        let launched = settings._makeAndPresentNativeWindows()
        #expect(launched.isEmpty)
        #expect(_SettingsWindowManager.shared.window == nil)

        let screen = Screen(SettingsLink(), width: 200, height: 60)
        try screen.click("Settings\u{2026}")
        let first = try #require(_SettingsWindowManager.shared.window)
        #expect(first.title == "Settings")
        #expect(first.contentView?.bounds.size.width == 520)
        #expect(first.contentView?.bounds.size.height == 360)

        // Clicking again reuses the same Settings window rather than spawning duplicates.
        try screen.click("Settings\u{2026}")
        let second = try #require(_SettingsWindowManager.shared.window)
        #expect(first === second)
    }

    @Test func menuBarExtraCreatesStatusItemAndPopoverWithoutOpeningRegularWindow() {
        let extra = MenuBarExtra("Status", systemImage: "star.fill") {
            Button("First") {}
            Divider()
            Button("Second") {}
        }
        let controller = _MenuBarExtraController(extra)
        defer { controller.remove() }

        #expect(controller.statusItem?.button?.image != nil)
        #expect(!controller.opensWindow)
        #expect(_MenuEntry.actions(in: controller.entries()).map(\.title) == ["First", "Second"])
        let window = _MenuBarExtraController(extra, environment: { $0._menuBarExtraStyle = WindowMenuBarExtraStyle() })
        defer { window.remove() }
        #expect(window.opensWindow)
    }

    @Test func menuBarExtraFollowsWhetherItIsInserted() async throws {
        let model = ShownModel()
        let extra = MenuBarExtra("Status", isInserted: Binding(get: { model.isShown }, set: { model.isShown = $0 })) { Text("a") }
        let controller = _MenuBarExtraController(extra)
        defer { controller.remove() }
        #expect(controller.statusItem == nil)
        model.isShown = true
        for _ in 0..<50 where controller.statusItem == nil { try await Task.sleep(for: .milliseconds(10)) }
        #expect(controller.statusItem?.title == "Status")
    }

    @Test func customPresentationDetentResolvesHeight() {
        let detent = PresentationDetent.custom(HalfPlusTwentyDetent.self)
        let context = PresentationDetent.Context(maxDetentValue: 400)
        #expect(detent.resolvedHeight(in: context) == 220)
        #expect(PresentationDetent.medium.resolvedHeight(in: context) == 200)
        #expect(PresentationDetent.fraction(0.25).resolvedHeight(in: context) == 100)
        #expect(PresentationDetent.height(600).resolvedHeight(in: context) == 400)
    }

    @Test func tabCustomizationPersistsAndResetsVisibility() {
        var customization = TabViewCustomization()
        #expect(customization[tab: "home"].sidebarVisibility == .automatic)
        #expect(customization[section: "main"].tabOrder == nil)

        customization[tab: "home"].sidebarVisibility = .hidden
        #expect(customization[sidebarVisibility: "home"] == .hidden)

        customization.resetVisibility()
        #expect(customization[tab: "home"].sidebarVisibility == .automatic)
    }

    @Test func utilityWindowCreatesFloatingUtilityPanel() {
        let scene = UtilityWindow("Inspector", id: "inspector") {
            Text("Tools")
        }
        let panel = scene.makeUtilityPanel()
        #expect(panel.title == "Inspector")
        #expect(panel.styleMask.contains(.utilityWindow))
        #expect(panel.isFloatingPanel)
        #expect(panel.hidesOnDeactivate)
        #expect(panel.contentView?.bounds.size.width == 320)
        #expect(panel.contentView?.bounds.size.height == 420)
    }

    @Test func appStoragePersistsAndReadsFromUserDefaultsSuite() throws {
        let suiteName = "atomic.tests.appstorage.\(UUID().uuidString)"
        let defaults = try #require(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let storage = AppStorage(wrappedValue: "light", "theme", store: defaults)
        #expect(storage.wrappedValue == "light")
        storage.wrappedValue = "dark"
        #expect(storage.wrappedValue == "dark")
        #expect(defaults.string(forKey: "theme") == "dark")
    }

    @Test func singleWindowSceneReusesWindowForSameIdentifier() {
        _SingleWindowManager.shared.reset()
        defer { _SingleWindowManager.shared.reset() }

        let scene = Window("About", id: "about") {
            Text("AtomicUI")
        }
        let first = scene.makeSingleWindow()
        let second = scene.makeSingleWindow()
        #expect(first === second)
        #expect(first.title == "About")
    }

    @Test func windowStyleAndToolbarStyleModifiersConfigureNSWindow() {
        _SingleWindowManager.shared.reset()
        let titled = Window("Standard Window", id: "test-titled") { Text("A") }
            .windowStyle(.titleBar)
            .defaultSize(width: 420, height: 240)
            ._makeAndPresentNativeWindows()
        #expect(titled.count == 1)
        #expect(titled[0].title == "Standard Window")
        #expect(titled[0].contentView?.bounds.size.width == 420)
        #expect(titled[0].contentView?.bounds.size.height == 240)
        #expect(titled[0].titleVisibility == .visible)
        #expect(!titled[0].styleMask.contains(.fullSizeContentView))

        let compact = Window("Compact Toolbar", id: "test-compact") {
            Text("Compact").toolbar { ToolbarItem(placement: .primaryAction) { Button("Refresh") {} } }
        }
            .windowToolbarStyle(.unifiedCompact)
            ._makeAndPresentNativeWindows()
        #expect(compact.count == 1)
        #expect(compact[0].title == "Compact Toolbar")
        #expect(compact[0].titleVisibility == .visible)
        #expect(!compact[0].styleMask.contains(.fullSizeContentView))
        #expect(compact[0].toolbarStyle == .unifiedCompact)

        let hidden = Window("Hidden Window", id: "test-hidden") { Text("B") }
            .windowStyle(.hiddenTitleBar)
            ._makeAndPresentNativeWindows()
        #expect(hidden.count == 1)
        #expect(hidden[0].titleVisibility == .hidden)
        #expect(hidden[0].styleMask.contains(.fullSizeContentView))

        let plain = Window("Plain Window", id: "test-plain") { Text("C") }
            .windowStyle(.plain)
            ._makeAndPresentNativeWindows()
        #expect(plain.count == 1)
        #expect(plain[0].styleMask.contains(.borderless))
        #expect(!plain[0].styleMask.contains(.titled))

        _SingleWindowManager.shared.reset()
    }
}

@Observable private final class ShownModel { var isShown = false }
#endif
