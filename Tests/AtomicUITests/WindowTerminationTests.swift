import Testing
@testable import AtomicUI
#if os(macOS)
import AppKit
private typealias Application = AppKit.NSApplication
private final class ClosingDelegate: NSObject, AppKit.NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: Application) -> Bool { true }
}
#elseif os(Windows)
import AtomicKit
private typealias Application = AtomicKit.NSApplication
@MainActor private final class ClosingDelegate: AtomicKit.NSApplicationDelegate {
    func applicationDidFinishLaunching(_ notification: Any) {}
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: Application) -> Bool { true }
}
#endif

@Suite @MainActor struct WindowTerminationTests {
    @Test func aSingleWindowEndsTheApp() {
        let registry = _SceneRegistry()
        registry.launch(Window("Only", id: "only") { EmptyView() }.defaultLaunchBehavior(.suppressed)._sceneEntries())
        #expect(registry.endsWithItsWindow)
    }

    @Test func aWindowGroupKeepsTheAppOpen() {
        let registry = _SceneRegistry()
        registry.launch(WindowGroup { EmptyView() }.defaultLaunchBehavior(.suppressed)._sceneEntries())
        #expect(!registry.endsWithItsWindow)
        let delegate = ClosingDelegate()
        let bridge = _AppDelegate(next: delegate)
        bridge.registry = registry
        #expect(bridge.applicationShouldTerminateAfterLastWindowClosed(.shared))
    }
}
