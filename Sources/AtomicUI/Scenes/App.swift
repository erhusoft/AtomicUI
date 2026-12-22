import AtomicCore
import AtomicKit

/// A type that represents the structure and behavior of an app (`SwiftUI.App`).
@MainActor
public protocol App {
    /// The type of scene representing the content of all windows in the app.
    associatedtype Body: Scene

    /// The content and behavior of the app.
    @SceneBuilder var body: Self.Body { get }

    /// Creates an instance of the app using the default initializer.
    init()
}

extension App {
    /// Initializes and runs the app.
    public static func main() {
        let app = Self()
        let scene = app.body
        #if os(macOS) || os(Windows)
        let appInstance = NSApplication.shared
        appInstance.setActivationPolicy(.regular)
        #if os(macOS)
        _installApplicationDelegate(of: app)
        #endif
        let windows = scene._makeAndPresentNativeWindows()
        for window in windows {
            window.center()
            window.makeKeyAndOrderFront(nil)
        }
        #if os(macOS)
        _MainMenu.shared.install()
        #endif
        appInstance.activate(ignoringOtherApps: true)
        appInstance.run()
        #else
        fatalError("AtomicUI application hosting is not implemented on this platform; the Linux backend is pending.")
        #endif
    }
}
