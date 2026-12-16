import AtomicCore

/// An action that dismisses a presentation (`SwiftUI.DismissAction`).
public struct DismissAction: Sendable {
    private let action: @Sendable () -> Void

    public init(action: @escaping @Sendable () -> Void = {}) {
        self.action = action
    }

    /// Dismisses the presentation.
    public func callAsFunction() {
        action()
    }
}

struct DismissActionKey: EnvironmentKey {
    static let defaultValue: DismissAction = DismissAction()
}

extension EnvironmentValues {
    /// An action that dismisses the current presentation.
    public var dismiss: DismissAction {
        get { self[DismissActionKey.self] }
        set { self[DismissActionKey.self] = newValue }
    }
}
