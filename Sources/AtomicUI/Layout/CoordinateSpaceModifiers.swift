import Foundation
@_spi(Host) import AtomicCore

/// A view modifier that assigns a coordinate space name to a view.
public struct _CoordinateSpaceModifier<T: Hashable>: _RemoveGlobalActorIsolation, ViewModifier {
    public var name: T

    public init(name: T) {
        self.name = name
    }

    public func body(content: Content) -> some View {
        content._assignCoordinateSpace(name: AnyHashable(name))
    }
}

nonisolated extension View {
    /// Assigns a coordinate space name to the view.
    public func coordinateSpace<T: Hashable>(name: T) -> ModifiedContent<Self, _CoordinateSpaceModifier<T>> {
        modifier(_CoordinateSpaceModifier(name: name))
    }

    /// Assigns a named coordinate space to the view.
    public func coordinateSpace(_ name: NamedCoordinateSpace) -> ModifiedContent<Self, _CoordinateSpaceModifier<AnyHashable>> {
        modifier(_CoordinateSpaceModifier(name: name.name))
    }
}
