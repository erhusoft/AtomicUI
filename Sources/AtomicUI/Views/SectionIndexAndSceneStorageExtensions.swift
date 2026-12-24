import Foundation
import AtomicCore

// MARK: - SceneStorageTransformBox

/// Transform storage wrapper for scene storage values (`SwiftUI.SceneStorageTransformBox`).
open class SceneStorageTransformBox: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

// MARK: - Section Index Types

/// Index label for list or table sections (`SwiftUI.SectionIndexLabel`).
public enum SectionIndexLabel: Sendable, Hashable {
    case text(String)
    case image(String)
}

/// Trait key for section index labels (`SwiftUI.SectionIndexLabelKey`).
public struct SectionIndexLabelKey: Sendable {
    public static var defaultValue: SectionIndexLabel? { nil }
}

/// Trait key for section index titles (`SwiftUI.SectionIndexTitleKey`).
public struct SectionIndexTitleKey: Sendable {
    public static var defaultValue: String? { nil }
}

// MARK: - Spatial Event Phase & Nested Types

extension SpatialEventCollection.Event {
    /// Interaction phase for a spatial event (`SwiftUI.SpatialEventCollection.Event.Phase`).
    public enum Phase: Sendable, Hashable {
        case began
        case active
        case ended
        case cancelled
    }
}

// MARK: - View Modifiers and Preview Extensions

nonisolated extension View {
    /// Extension on View for PreviewTrait configuration.
    public func previewDisplayName(_ name: String?) -> some View {
        self
    }
}
