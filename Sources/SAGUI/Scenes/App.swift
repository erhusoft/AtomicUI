import SAGCore
#if os(Windows)
import WinAppKit
#endif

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
        #if os(Windows)
        let _ = scene._makeAndPresentNativeWindows()
        NSApp.run()
        #else
        let _ = scene
        #endif
    }
}
