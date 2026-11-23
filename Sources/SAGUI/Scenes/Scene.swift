import SAGCore

/// A part of an app's user interface with a lifecycle managed by the system (`SwiftUI.Scene`).
@MainActor
public protocol Scene {
    /// The type of scene representing the body of this scene.
    associatedtype Body: Scene

    /// The content and behavior of the scene.
    @SceneBuilder var body: Self.Body { get }
}

extension Never: Scene {
    public typealias Body = Never

    public var body: Never {
        fatalError("Never.body cannot be evaluated")
    }
}
