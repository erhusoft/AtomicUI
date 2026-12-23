#if os(macOS)
import AppKit
import Testing
@testable import AtomicUI

private final class RecordingDelegate: NSObject, AppKit.NSApplicationDelegate {
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: AppKit.NSApplication) -> Bool { true }
}

private struct DelegatedApp: AtomicUI.App {
    @AtomicUI.NSApplicationDelegateAdaptor(RecordingDelegate.self) var delegate
    var body: some AtomicUI.Scene { AtomicUI.WindowGroup { AtomicUI.EmptyView() } }
}

@MainActor
@Suite(.serialized)
struct ApplicationDelegateAdaptorTests {
    @Test func theAdaptorsDelegateBecomesTheApplications() {
        let previous = AppKit.NSApplication.shared.delegate
        defer { AppKit.NSApplication.shared.delegate = previous }
        let app = DelegatedApp()
        _installApplicationDelegate(of: app)
        // SwiftUI has one of its own too, that hands over to the one of the app.
        #expect((AppKit.NSApplication.shared.delegate as? _AppDelegate)?.next === app.delegate)
    }
}
#endif
