#if canImport(Darwin)
import Foundation

/// A property that holds the delegate its app asks for.
protocol _ApplicationDelegateProviding {
    var _applicationDelegate: NSObject { get }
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
    guard let delegate = providers.first?._applicationDelegate else { return }
    installedDelegate = delegate
    if let native = delegate as? any AppKit.NSApplicationDelegate {
        AppKit.NSApplication.shared.delegate = native
    }
    if let kit = delegate as? any AtomicKit.NSApplicationDelegate {
        AtomicKit.NSApplication.shared.delegate = kit
    }
}
#endif
