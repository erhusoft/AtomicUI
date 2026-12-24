import AtomicCore
import AtomicKit

/// A result builder for composing scenes (`SwiftUI.SceneBuilder`).
@resultBuilder
public struct SceneBuilder {
    @MainActor @preconcurrency
    public static func buildBlock() -> EmptyScene {
        EmptyScene()
    }

    @MainActor @preconcurrency
    public static func buildBlock<Content: Scene>(_ content: Content) -> Content {
        content
    }

    @_disfavoredOverload @MainActor @preconcurrency
    public static func buildBlock<each Content: Scene>(_ content: repeat each Content) -> TupleScene<(repeat each Content)> {
        TupleScene((repeat each content))
    }

    @MainActor @preconcurrency
    public static func buildExpression<Content: Scene>(_ content: Content) -> Content {
        content
    }

    @MainActor @preconcurrency
    public static func buildOptional<Content: Scene>(_ content: Content?) -> Content? {
        content
    }

    @MainActor @preconcurrency
    public static func buildLimitedAvailability<Content: Scene>(_ content: Content) -> Content {
        content
    }
}

extension Optional: Scene where Wrapped: Scene {
    public var body: Never {
        fatalError("Optional.body cannot be evaluated")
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

#if os(macOS) || os(Windows)
extension Optional: _SceneInternal, _SceneEntryProviding where Wrapped: Scene {
    func _entries() -> [_SceneEntry] { self?._sceneEntries() ?? [] }

    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        self?._makeAndPresentNativeWindows() ?? []
    }
}

extension EmptyScene: _SceneInternal {
    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        []
    }
}

extension TupleScene: _SceneInternal {
    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        var windows: [AtomicKit.NSWindow] = []
        for child in Mirror(reflecting: value).children {
            if let scene = child.value as? any Scene {
                windows.append(contentsOf: scene._makeAndPresentNativeWindows())
            }
        }
        return windows
    }
}
#endif
