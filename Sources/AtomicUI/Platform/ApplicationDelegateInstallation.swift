#if canImport(Darwin)
import Foundation

/// A property that holds the delegate its app asks for.
protocol _ApplicationDelegateProviding {
    var _applicationDelegate: NSObject { get }
}
#elseif os(Windows)

/// A property that holds the delegate its app asks for.
protocol _ApplicationDelegateProviding {
    var _applicationDelegate: AnyObject { get }
}
#endif

#if os(macOS)
import AppKit
import class AtomicKit.NSApplication
import protocol AtomicKit.NSApplicationDelegate

/// `NSApplication` keeps its delegate weakly; the app lives as long as the process, and so does its delegate.
@MainActor private var installedDelegate: NSObject?

/// Makes the delegate an app declares with `@NSApplicationDelegateAdaptor` the one of the running application, for
/// whichever of AppKit's and AtomicKit's delegate protocols it adopts.
@MainActor func _installApplicationDelegate<A: App>(of app: A) {
    let providers = Mirror(reflecting: app).children.lazy.compactMap { $0.value as? any _ApplicationDelegateProviding }
    let delegate = providers.first?._applicationDelegate
    installedDelegate = delegate
    // The app has one of ours, which hands over to that of the app all that it does not do.
    let own = _AppDelegate(next: delegate as? any AppKit.NSApplicationDelegate)
    ownDelegate = own
    AppKit.NSApplication.shared.delegate = own
    if let kit = delegate as? any AtomicKit.NSApplicationDelegate {
        AtomicKit.NSApplication.shared.delegate = kit
    }
}

@MainActor private var ownDelegate: _AppDelegate?

/// What an app does with its windows when nobody says otherwise.
@MainActor final class _AppDelegate: NSObject, AppKit.NSApplicationDelegate {
    nonisolated(unsafe) let next: (any AppKit.NSApplicationDelegate)?
    var registry = _SceneRegistry.shared

    init(next: (any AppKit.NSApplicationDelegate)?) { self.next = next }

    /// An activity that started somewhere else goes on in a view that asks for it, in a window made for it if needed.
    func application(_ application: AppKit.NSApplication, continue userActivity: NSUserActivity,
                     restorationHandler: @escaping ([any AppKit.NSUserActivityRestoring]) -> Void) -> Bool {
        if next?.application?(application, continue: userActivity, restorationHandler: restorationHandler) == true { return true }
        registry.prepare(forEvent: userActivity.targetContentIdentifier ?? userActivity.activityType)
        return _SystemEvents.shared.deliver(userActivity)
    }

    /// The icon of the Dock opens a window when there is none.
    func applicationShouldHandleReopen(_ sender: AppKit.NSApplication, hasVisibleWindows: Bool) -> Bool {
        if let answer = next?.applicationShouldHandleReopen?(sender, hasVisibleWindows: hasVisibleWindows) { return answer }
        if !hasVisibleWindows { registry.reopen() }
        return true
    }

    /// An app that has only one window ends with it.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: AppKit.NSApplication) -> Bool {
        next?.applicationShouldTerminateAfterLastWindowClosed?(sender) ?? registry.endsWithItsWindow
    }

    override nonisolated func responds(to selector: Selector!) -> Bool {
        super.responds(to: selector) || next?.responds(to: selector) == true
    }

    override nonisolated func forwardingTarget(for selector: Selector!) -> Any? { next }
}
#endif

#if os(Windows)
import AtomicKit

/// `NSApplication` keeps its delegate weakly; the app lives as long as the process, and so does its delegate.
@MainActor private var installedDelegate: AnyObject?

/// Makes the delegate an app declares with `@NSApplicationDelegateAdaptor` the one of the running application, when it
/// adopts `AtomicKit.NSApplicationDelegate`.
@MainActor func _installApplicationDelegate<A: App>(of app: A) {
    let providers = Mirror(reflecting: app).children.lazy.compactMap { $0.value as? any _ApplicationDelegateProviding }
    let delegate = providers.first?._applicationDelegate
    installedDelegate = delegate
    // The app has one of ours, which hands over to that of the app all that it does not do.
    let own = _AppDelegate(next: delegate as? any NSApplicationDelegate)
    ownDelegate = own
    NSApplication.shared.delegate = own
}

@MainActor private var ownDelegate: _AppDelegate?

/// What an app does with its windows when nobody says otherwise.
@MainActor final class _AppDelegate: NSApplicationDelegate {
    nonisolated(unsafe) let next: (any NSApplicationDelegate)?
    var registry = _SceneRegistry.shared

    init(next: (any NSApplicationDelegate)?) { self.next = next }

    func applicationDidFinishLaunching(_ notification: Any) {
        next?.applicationDidFinishLaunching(notification)
    }

    /// An app whose scenes are not one window alone goes on without windows, as on the Mac.
    func applicationShouldTerminateAfterLastWindowClosed(_ sender: NSApplication) -> Bool {
        sender.shouldTerminateAfterLastWindowClosed(delegate: next, fallback: registry.endsWithItsWindow)
    }
}
#endif
