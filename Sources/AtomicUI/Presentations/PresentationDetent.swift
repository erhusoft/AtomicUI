import AtomicCore

/// A protocol for defining custom presentation detents (`SwiftUI.CustomPresentationDetent`).
public protocol CustomPresentationDetent {
    static func height(in context: Self.Context) -> CGFloat?
}

extension CustomPresentationDetent {
    public typealias Context = PresentationDetent.Context
}

/// A type that specifies the height of a sheet presentation (`SwiftUI.PresentationDetent`).
public struct PresentationDetent: Hashable, Equatable, Sendable {
    public enum Identifier: Hashable, Equatable, Sendable {
        case medium
        case large
        case fraction(Double)
        case height(Double)
        case custom(ObjectIdentifier)
    }

    public let id: Identifier
    private let resolver: (@Sendable (Context) -> Double?)?

    public init(id: Identifier) {
        self.id = id
        self.resolver = nil
    }

    private init(id: Identifier, resolver: @escaping @Sendable (Context) -> Double?) {
        self.id = id
        self.resolver = resolver
    }

    public static func == (lhs: PresentationDetent, rhs: PresentationDetent) -> Bool {
        lhs.id == rhs.id
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(id)
    }

    /// A detent representing roughly half the screen height.
    public static let medium = PresentationDetent(id: .medium)

    /// A detent representing the full sheet height.
    public static let large = PresentationDetent(id: .large)

    /// A detent with a specific fraction of the available screen height.
    public static func fraction(_ fraction: Double) -> PresentationDetent {
        PresentationDetent(id: .fraction(fraction))
    }

    /// A detent with a specific height in points.
    public static func height(_ height: Double) -> PresentationDetent {
        PresentationDetent(id: .height(height))
    }

    /// A detent whose height is computed dynamically by a `CustomPresentationDetent` type.
    public static func custom<D: CustomPresentationDetent>(_ type: D.Type) -> PresentationDetent {
        PresentationDetent(id: .custom(ObjectIdentifier(type)), resolver: Self.height(of: D.self))
    }

    private static func height<D: CustomPresentationDetent>(of type: D.Type) -> @Sendable (Context) -> Double? {
        // A type is the same everywhere.
        nonisolated(unsafe) let type = type
        return { type.height(in: $0).map { Double($0) } }
    }

    /// Resolves the concrete height in points for `context`.
    public func resolvedHeight(in context: Context) -> Double? {
        switch id {
        case .medium: return context.maxDetentValue * 0.5
        case .large: return context.maxDetentValue
        case .fraction(let value): return context.maxDetentValue * value
        case .height(let value): return min(value, context.maxDetentValue)
        case .custom: return resolver?(context)
        }
    }

    /// Context for calculating custom presentation detents (`SwiftUI.PresentationDetent.Context`).
    public struct Context: Sendable {
        public var maxDetentValue: CGFloat

        public init(maxDetentValue: CGFloat = 0) {
            self.maxDetentValue = maxDetentValue
        }
    }
}

/// An anchor for popover presentation (`SwiftUI.PopoverAttachmentAnchor`).
public enum PopoverAttachmentAnchor: Sendable {
    /// A part of the presenting view, or all of it.
    case rect(Anchor<LayoutRect>.Source)
    /// A point of the presenting view, as a share of its size.
    case point(UnitPoint)
}
