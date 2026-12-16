import AtomicCore

/// A result builder for composing scenes (`SwiftUI.SceneBuilder`).
@resultBuilder
public struct SceneBuilder {
    @MainActor
    public static func buildBlock() -> EmptyScene {
        EmptyScene()
    }

    @MainActor
    public static func buildBlock<Content: Scene>(_ content: Content) -> Content {
        content
    }

    @MainActor
    public static func buildBlock<C0: Scene, C1: Scene>(_ c0: C0, _ c1: C1) -> TupleScene<(C0, C1)> {
        TupleScene((c0, c1))
    }

    @MainActor
    public static func buildBlock<C0: Scene, C1: Scene, C2: Scene>(_ c0: C0, _ c1: C1, _ c2: C2) -> TupleScene<(C0, C1, C2)> {
        TupleScene((c0, c1, c2))
    }
}


/// An empty scene that contains no content.
public struct EmptyScene: Scene {
    public typealias Body = Never

    public init() {}

    public var body: Never {
        fatalError("EmptyScene.body cannot be evaluated")
    }
}

/// A scene containing a tuple of scene components.
public struct TupleScene<T>: Scene {
    public typealias Body = Never

    public var value: T

    public init(_ value: T) {
        self.value = value
    }

    public var body: Never {
        fatalError("TupleScene.body cannot be evaluated")
    }
}
