import Foundation
import AtomicCore

// MARK: - Dismiss Actions & Behaviors

/// An action that closes or dismisses a window (`SwiftUI.DismissWindowAction`).
public struct DismissWindowAction: Sendable {
    private let action: @Sendable (String?) -> Void

    public init(action: @escaping @Sendable (String?) -> Void = { _ in }) {
        self.action = action
    }

    public func callAsFunction(id: String? = nil) {
        action(id)
    }
}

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
public enum DismissBehavior: Sendable, Equatable, Hashable {
    case automatic
    case interactive
    case disabled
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
public struct _DraggingModifier: ViewModifier, Sendable {
    public init() {}
    public func body(content: Content) -> some View {
        content
    }
}

// MARK: - Edit Actions & Controls

/// Available editing actions for a collection view (`SwiftUI.EditActions`).
public struct EditActions: OptionSet, Sendable {
    public let rawValue: UInt32

    public init(rawValue: UInt32) {
        self.rawValue = rawValue
    }

    public static let delete = EditActions(rawValue: 1 << 0)
    public static let move = EditActions(rawValue: 1 << 1)
    public static let all: EditActions = [.delete, .move]
}

/// A button that triggers editing mode (`SwiftUI.EditButton`).
public struct EditButton: View {
    public init() {}

    public var body: some View {
        Button("Edit") {}
    }
}

/// Content representation for editable collections (`SwiftUI.EditableCollectionContent`).
public struct EditableCollectionContent: Sendable {
    public init() {}
}

// MARK: - EquatableView

/// A view wrapper that compares its content for equality before re-evaluating body (`SwiftUI.EquatableView`).
public struct EquatableView<Content: View & Equatable>: View {
    public let content: Content

    public init(content: Content) {
        self.content = content
    }

    public var body: Content {
        content
    }
}

// MARK: - DisplayProxy & DocumentGroupLaunchScene

/// Proxy representing display attributes (`SwiftUI.DisplayProxy`).
public struct DisplayProxy: Sendable {
    public init() {}
}

/// A scene that presents a launch interface for a document group (`SwiftUI.DocumentGroupLaunchScene`).
public struct DocumentGroupLaunchScene: Scene {
    public init() {}

    public var body: some Scene {
        WindowGroup {
            Text("Launch Scene")
        }
    }
}
