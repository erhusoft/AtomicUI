import Foundation
import AtomicCore

// MARK: - ExpansionState

/// Expansion state for collapsible outline items (`SwiftUI.ExpansionState`).
public enum ExpansionState: Sendable, Hashable, CustomStringConvertible {
    case collapsed
    case expanded

    public var description: String {
        switch self {
        case .collapsed: return "collapsed"
        case .expanded: return "expanded"
        }
    }
}

// MARK: - LimitedAvailability Commands & Storages

/// Base storage class for command content with limited platform availability (`SwiftUI.LimitedAvailabilityCommandContentStorageBase`).
open class LimitedAvailabilityCommandContentStorageBase: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

/// Commands container for limited platform availability (`SwiftUI.LimitedAvailabilityCommandContent`).
public struct LimitedAvailabilityCommandContent: Commands, Sendable {
    public let storage: LimitedAvailabilityCommandContentStorageBase

    public init(storage: LimitedAvailabilityCommandContentStorageBase = LimitedAvailabilityCommandContentStorageBase()) {
        self.storage = storage
    }

    public var body: some Commands {
        EmptyCommands()
    }
}

// MARK: - Core Types Extensions in SwiftUI

extension Binding {
    /// Convenience helper for toggling a boolean binding.
    public func toggle() where Value == Bool {
        wrappedValue.toggle()
    }
}

extension EmptyModifier: _SceneModifier {
    public static func _makeScene(
        modifier: _GraphValue<EmptyModifier>,
        inputs: _SceneInputs,
        body: @escaping (_Graph, _SceneInputs) -> _SceneOutputs
    ) -> _SceneOutputs {
        _SceneOutputs()
    }
}

extension ForEach: _AccessibilityRotorContentProtocol {}
extension Group: _AccessibilityRotorContentProtocol {}

/// Explicit typealias and trait for linked groups (`SwiftUI.IsLinkedGroupTraitKey`).
public typealias IsLinkedGroupTraitKey = _IsLinkedGroupTraitKey
