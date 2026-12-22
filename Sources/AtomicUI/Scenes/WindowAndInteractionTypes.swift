import AtomicCore

// MARK: - TouchBarItemPresence

/// The presence requirement of a Touch Bar item (`SwiftUI.TouchBarItemPresence`).
public enum TouchBarItemPresence: Int, Sendable, Hashable, CaseIterable {
    case required = 0
    case optional = 1
}

// MARK: - AutomaticHoverEffect

/// The default hover effect applied to interactive elements (`SwiftUI.AutomaticHoverEffect`).
public struct AutomaticHoverEffect: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticImmersionStyle

/// The default immersion style for immersive spaces (`SwiftUI.AutomaticImmersionStyle`).
public struct AutomaticImmersionStyle: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticMenuBarExtraStyle

/// The default menu bar extra style (`SwiftUI.AutomaticMenuBarExtraStyle`).
public struct AutomaticMenuBarExtraStyle: Sendable, Equatable {
    public init() {}
}

// MARK: - AlternatingRowBackgroundBehavior

/// The behavior for displaying alternating row backgrounds (`SwiftUI.AlternatingRowBackgroundBehavior`).
public struct AlternatingRowBackgroundBehavior: Sendable, Equatable, Hashable {
    private enum Storage: Sendable, Equatable, Hashable {
        case automatic
        case enabled
        case disabled
    }

    private let storage: Storage

    private init(storage: Storage) {
        self.storage = storage
    }

    /// The default behavior determined by the system.
    public static let automatic = AlternatingRowBackgroundBehavior(storage: .automatic)

    /// Always displays alternating row backgrounds.
    public static let enabled = AlternatingRowBackgroundBehavior(storage: .enabled)

    /// Never displays alternating row backgrounds.
    public static let disabled = AlternatingRowBackgroundBehavior(storage: .disabled)
}
