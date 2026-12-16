import Foundation
import AtomicCore

// MARK: - CompositorContent Protocol

/// The content rendered in a spatial compositor layer (`SwiftUI.CompositorContent`).
public protocol CompositorContent {
    associatedtype CompositorBody: CompositorContent
    @CompositorContentBuilder var compositorBody: Self.CompositorBody { get }
}

public struct _EmptyCompositorContent: CompositorContent {
    public var compositorBody: _EmptyCompositorContent {
        self
    }
}

// MARK: - AnyCompositorContent

/// A type-erased compositor content (`SwiftUI.AnyCompositorContent`).
public struct AnyCompositorContent: CompositorContent {
    public let storage: Any

    public init<Content: CompositorContent>(_ content: Content) {
        self.storage = content
    }

    public var compositorBody: _EmptyCompositorContent {
        _EmptyCompositorContent()
    }
}

// MARK: - _CompositorContentBodyAdaptor

/// Internal adaptor for compositor content body (`SwiftUI._CompositorContentBodyAdaptor`).
public struct _CompositorContentBodyAdaptor<Content: CompositorContent>: CompositorContent {
    public let content: Content

    public init(content: Content) {
        self.content = content
    }

    public var compositorBody: Content.CompositorBody {
        content.compositorBody
    }
}

// MARK: - _LimitedAvailabilityCompositorContent

/// Content wrapper for platform-limited compositor content (`SwiftUI._LimitedAvailabilityCompositorContent`).
public struct _LimitedAvailabilityCompositorContent<Content: CompositorContent>: CompositorContent {
    public let content: Content

    public init(content: Content) {
        self.content = content
    }

    public var compositorBody: Content.CompositorBody {
        content.compositorBody
    }
}

// MARK: - CompositorContentBuilder

/// A result builder that constructs compositor content hierarchies (`SwiftUI.CompositorContentBuilder`).
@resultBuilder
public struct CompositorContentBuilder {
    public static func buildBlock<C: CompositorContent>(_ content: C) -> C {
        content
    }

    public static func buildBlock<C1: CompositorContent, C2: CompositorContent>(_ c1: C1, _ c2: C2) -> _TupleCompositorContent<(C1, C2)> {
        _TupleCompositorContent(value: (c1, c2))
    }

    public static func buildOptional<C: CompositorContent>(_ content: C?) -> _TupleCompositorContent<C?> {
        _TupleCompositorContent(value: content)
    }

    public static func buildEither<C: CompositorContent>(first content: C) -> AnyCompositorContent {
        AnyCompositorContent(content)
    }

    public static func buildEither<C: CompositorContent>(second content: C) -> AnyCompositorContent {
        AnyCompositorContent(content)
    }
}

/// A tuple compositor content.
public struct _TupleCompositorContent<T>: CompositorContent {
    public let value: T

    public init(value: T) {
        self.value = value
    }

    public var compositorBody: _EmptyCompositorContent {
        _EmptyCompositorContent()
    }
}

// MARK: - ImmersiveSpaceContent Protocol

/// The content rendered inside an immersive space (`SwiftUI.ImmersiveSpaceContent`).
public protocol ImmersiveSpaceContent {
    associatedtype ImmersiveSpaceBody: ImmersiveSpaceContent
    @ImmersiveSpaceContentBuilder var immersiveSpaceBody: Self.ImmersiveSpaceBody { get }
}

public struct _EmptyImmersiveSpaceContent: ImmersiveSpaceContent {
    public var immersiveSpaceBody: _EmptyImmersiveSpaceContent {
        self
    }
}

// MARK: - ImmersiveSpaceContentBuilder

/// A result builder that constructs immersive space content hierarchies (`SwiftUI.ImmersiveSpaceContentBuilder`).
@resultBuilder
public struct ImmersiveSpaceContentBuilder {
    public static func buildBlock<C: ImmersiveSpaceContent>(_ content: C) -> C {
        content
    }

    public static func buildBlock<C1: ImmersiveSpaceContent, C2: ImmersiveSpaceContent>(_ c1: C1, _ c2: C2) -> _TupleImmersiveSpaceContent<(C1, C2)> {
        _TupleImmersiveSpaceContent(value: (c1, c2))
    }

    public static func buildOptional<C: ImmersiveSpaceContent>(_ content: C?) -> _TupleImmersiveSpaceContent<C?> {
        _TupleImmersiveSpaceContent(value: content)
    }

    public static func buildEither<C: ImmersiveSpaceContent>(first content: C) -> _TupleImmersiveSpaceContent<C> {
        _TupleImmersiveSpaceContent(value: content)
    }

    public static func buildEither<C: ImmersiveSpaceContent>(second content: C) -> _TupleImmersiveSpaceContent<C> {
        _TupleImmersiveSpaceContent(value: content)
    }
}

/// A tuple immersive space content.
public struct _TupleImmersiveSpaceContent<T>: ImmersiveSpaceContent {
    public let value: T

    public init(value: T) {
        self.value = value
    }

    public var immersiveSpaceBody: _EmptyImmersiveSpaceContent {
        _EmptyImmersiveSpaceContent()
    }
}
