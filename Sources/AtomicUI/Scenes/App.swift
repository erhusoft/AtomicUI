import AtomicCore
import AtomicKit

/// A type that represents the structure and behavior of an app (`SwiftUI.App`).
@MainActor @preconcurrency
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
        // The backend of the system goes in before the first window or alert (on macOS there is nothing to install).
        AtomicKitBackend.install()
        #if os(macOS) || os(Windows)
        let appInstance = AtomicKit.NSApplication.shared
        appInstance.setActivationPolicy(.regular)
        #if os(macOS)
        _isInApp = true
        _installApplicationDelegate(of: app)
        #elseif os(Windows)
        _isInApp = true
        _installApplicationDelegate(of: app)
        #endif
        let runner = _AppRunner(app)
        runner.launch()
        #if os(macOS)
        _MainMenu.shared.install()
        #endif
        appInstance.activate(ignoringOtherApps: true)
        withExtendedLifetime(runner) { appInstance.run() }
        #else
        fatalError("AtomicUI application hosting is not implemented on this platform; the Linux backend is pending.")
        #endif
    }
}
