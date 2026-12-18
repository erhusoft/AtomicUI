import AtomicCore

/// A type that specifies the height of a sheet presentation (`SwiftUI.PresentationDetent`).
public struct PresentationDetent: Hashable, Equatable, Sendable {
    public enum Identifier: Hashable, Equatable, Sendable {
        case medium
        case large
        case fraction(Double)
        case height(Double)
    }

    public let id: Identifier

    public init(id: Identifier) {
        self.id = id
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

    /// Context for calculating custom presentation detents (`SwiftUI.PresentationDetent.Context`).
    public struct Context: Sendable {
        public var maxDetentValue: Double

        public init(maxDetentValue: Double = 0) {
            self.maxDetentValue = maxDetentValue
        }
    }
}

/// An anchor for popover presentation (`SwiftUI.PopoverAttachmentAnchor`).
public enum PopoverAttachmentAnchor: Sendable {
    case rect(LayoutRect)
    case point(LayoutPoint)

    /// Uses a normalized point in the presenting view.
    public static func point(_ point: UnitPoint) -> Self {
        .point(LayoutPoint(x: point.x, y: point.y))
    }
}
