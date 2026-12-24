import AtomicCore
import AtomicKit

/// A part of an app's user interface with a lifecycle managed by the system (`SwiftUI.Scene`).
@MainActor @preconcurrency
public protocol Scene {
    /// The type of scene representing the body of this scene.
    associatedtype Body: Scene

    /// The content and behavior of the scene.
    @SceneBuilder var body: Self.Body { get }
}

/// Internal scene protocol capable of presenting native window instances.
@MainActor @preconcurrency
public protocol _SceneInternal {
    #if os(macOS) || os(Windows)
    func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow]
    #endif
}

#if os(macOS) || os(Windows)
extension Scene {
    @MainActor @preconcurrency
    public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        if let internalScene = self as? _SceneInternal {
            return internalScene._makeAndPresentNativeWindows()
        }
        if Body.self == Never.self {
            return []
        }
        return body._makeAndPresentNativeWindows()
    }
}
#endif // Linux window presentation is pending.

extension Never: Scene {
    public typealias Body = Never

    public var body: Never {
        fatalError("Never.body cannot be evaluated")
    }
}
