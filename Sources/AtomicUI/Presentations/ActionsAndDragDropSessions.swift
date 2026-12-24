import Foundation
import AtomicCore

// MARK: - Dismiss Actions & Behaviors

/// An action that dismisses a search interaction (`SwiftUI.DismissSearchAction`).
public struct DismissSearchAction: Sendable {
    private let action: @Sendable () -> Void

    public init(action: @escaping @Sendable () -> Void = {}) {
        self.action = action
    }

    public func callAsFunction() {
        action()
    }
}

/// The behavior when dismissing presentation interfaces (`SwiftUI.DismissBehavior`).
public struct DismissBehavior: Sendable, Equatable, Hashable {
    private let isDestructive: Bool
    /// As when the user closes it: what it presents or has not saved can keep it open.
    public static let interactive = DismissBehavior(isDestructive: false)
    /// Whatever it presents or has not saved.
    public static let destructive = DismissBehavior(isDestructive: true)
}

private struct DismissBehaviorKey: TransactionKey { static let defaultValue = DismissBehavior.interactive }

extension Transaction {
    /// How windows are closed in this transaction (`SwiftUI.Transaction.dismissBehavior`).
    public var dismissBehavior: DismissBehavior {
        get { self[DismissBehaviorKey.self] }
        set { self[DismissBehaviorKey.self] = newValue }
    }
}

/// The dismiss behavior for actions in a menu (`SwiftUI.MenuActionDismissBehavior`).
public enum MenuActionDismissBehavior: Sendable, Equatable, Hashable {
    case automatic
    case enabled
    case disabled
}

/// The mode for dismissing the keyboard when scrolling (`SwiftUI.ScrollDismissesKeyboardMode`).
public enum ScrollDismissesKeyboardMode: Sendable, Equatable, Hashable {
    case automatic
    case immediately
    case interactively
    case never
}

// MARK: - Drag & Drop Sessions and Configurations

/// A session representing an active drag interaction (`SwiftUI.DragSession`).
public struct DragSession: Sendable {
    public init() {}
}

/// A session representing an active drop interaction (`SwiftUI.DropSession`).
public struct DropSession: Sendable {
    public init() {}
}

/// Configuration settings for drag interactions (`SwiftUI.DragConfiguration`).
public struct DragConfiguration: Sendable {
    public init() {}
}

/// Configuration settings for drop interactions (`SwiftUI.DropConfiguration`).
public struct DropConfiguration: Sendable {
    public init() {}
}

/// Previews formation behavior during drag-and-drop (`SwiftUI.DragDropPreviewsFormation`).
public struct DragDropPreviewsFormation: Sendable, Equatable, Hashable {
    public init() {}
}

/// An internal modifier applied during dragging (`SwiftUI._DraggingModifier`).
public struct _DraggingModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public init() {}
    public func body(content: Content) -> some View {
        content
    }
}

// MARK: - Edit Actions & Controls

/// A button that triggers editing mode (`SwiftUI.EditButton`).
public struct EditButton: _RemoveGlobalActorIsolation, View {
    public init() {}

    public var body: some View {
        Button("Edit") {}
    }
}

// MARK: - DisplayProxy & DocumentGroupLaunchScene

/// A scene that presents a launch interface for a document group (`SwiftUI.DocumentGroupLaunchScene`).
public struct DocumentGroupLaunchScene: Scene {
    public init() {}

    public var body: some Scene {
        WindowGroup {
            Text("Launch Scene")
        }
    }
}
