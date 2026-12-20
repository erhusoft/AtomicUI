#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct HalfPlusTwentyDetent: CustomPresentationDetent {
    static func height(in context: PresentationDetent.Context) -> Double? {
        context.maxDetentValue * 0.5 + 20
    }
}

@MainActor @Suite(.serialized) struct ScenesToolbarAndCustomizationTests {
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
        let ids = items.map(\.itemIdentifier)
        // Leading item, flexibleSpace, principal item, flexibleSpace, trailing item.
        #expect(ids.count == 5)
        #expect(ids[1] == .flexibleSpace)
        #expect(ids[3] == .flexibleSpace)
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
        try screen.click("Settings...")
        let first = try #require(_SettingsWindowManager.shared.window)
        #expect(first.title == "Settings")

        // Clicking again reuses the same Settings window rather than spawning duplicates.
        try screen.click("Settings...")
        let second = try #require(_SettingsWindowManager.shared.window)
        #expect(first === second)
    }

    @Test func menuBarExtraCreatesStatusItemAndPopoverWithoutOpeningRegularWindow() {
        let extra = MenuBarExtra("Status", systemImage: "star.fill") {
            Text("Menu Bar Content")
        }
        let controller = extra.makeStatusBarController()
        defer { controller.remove() }

        #expect(controller.statusItem.button?.image != nil)
        #expect(controller.popover.behavior == .transient)
        #expect(controller.popover.contentViewController != nil)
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
        #expect(!customization[tab: "inbox"].isHidden)
        #expect(!customization[section: "tools"].isHidden)

        customization[tab: "inbox"] = TabCustomization(isHidden: true)
        customization[section: "tools"].isHidden = true
        #expect(customization[tab: "inbox"].isHidden)
        #expect(customization[section: "tools"].isHidden)

        customization.resetVisibility()
        #expect(!customization[tab: "inbox"].isHidden)
        #expect(!customization[section: "tools"].isHidden)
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
}
#endif
