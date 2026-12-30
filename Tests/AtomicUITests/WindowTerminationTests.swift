import Testing
@testable import AtomicUI
#if os(macOS)
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
private typealias Application = AppKit.NSApplication
private final class ClosingDelegate: NSObject, AppKit.NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: Application) -> Bool { true }
}
#elseif os(Windows)
import AtomicKit
private typealias Application = AtomicKit.NSApplication
@MainActor private final class ClosingDelegate: _AppKitDelegate {
    init() {}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: Application) -> Bool { true }
}
#endif

@Suite @MainActor struct WindowTerminationTests {
    @Test func aSingleWindowEndsTheApp() {
        let registry = _SceneRegistry()
        registry.launch(Window("Only", id: "only") { EmptyView() }.defaultLaunchBehavior(.suppressed)._sceneEntries())
        #expect(registry.endsWithItsWindow)
    }

    @Test func windowGroupUsesThePlatformDefaultAndHonorsTheDelegate() {
        let registry = _SceneRegistry()
        registry.launch(WindowGroup { EmptyView() }.defaultLaunchBehavior(.suppressed)._sceneEntries())
        #if os(Windows)
        #expect(registry.endsWithItsWindow)
        #else
        #expect(!registry.endsWithItsWindow)
        #endif
        let delegate = ClosingDelegate()
        let bridge = _AppDelegate(next: delegate)
        bridge.registry = registry
        #expect(bridge.applicationShouldTerminateAfterLastWindowClosed(.shared))
    }

    @Test func aMenuBarExtraKeepsTheAppOpen() {
        let registry = _SceneRegistry()
        registry.launch([_SceneEntry(kind: .group, title: "Main"),
                         _SceneEntry(kind: .menuBarExtra, title: "Status")])
        #expect(!registry.endsWithItsWindow)
    }
}
