import AtomicCore

/// Placement options for toolbar items (`SwiftUI.ToolbarItemPlacement`).
public struct ToolbarItemPlacement: Equatable, Hashable, Sendable {
    public enum Role: Equatable, Hashable, Sendable {
        case automatic
        case primaryAction
        case cancellationAction
        case confirmationAction
        case navigation
        case status
    }

    public let role: Role

    public init(role: Role) {
        self.role = role
    }

    public static let automatic = ToolbarItemPlacement(role: .automatic)
    public static let primaryAction = ToolbarItemPlacement(role: .primaryAction)
    public static let cancellationAction = ToolbarItemPlacement(role: .cancellationAction)
    public static let confirmationAction = ToolbarItemPlacement(role: .confirmationAction)
    public static let navigation = ToolbarItemPlacement(role: .navigation)
    public static let status = ToolbarItemPlacement(role: .status)
}

/// An item that can be placed in a toolbar (`SwiftUI.ToolbarItem`).
public struct ToolbarItem<ID: Sendable, Content: View>: View, ToolbarContent {
    public let id: ID?
    public let placement: ToolbarItemPlacement
    public let content: Content

    public init(
        placement: ToolbarItemPlacement = .automatic,
        @ViewBuilder content: () -> Content
    ) where ID == Void {
        self.id = nil
        self.placement = placement
        self.content = content()
    }

    public init(
        id: ID,
        placement: ToolbarItemPlacement = .automatic,
        @ViewBuilder content: () -> Content
    ) {
        self.id = id
        self.placement = placement
        self.content = content()
    }

    public var body: some View {
        content
            .controlSize(.small)
            .buttonStyle(.borderless)
    }

    public var toolbarBody: _EmptyToolbarContent {
        _EmptyToolbarContent()
    }
}

/// A group of toolbar items (`SwiftUI.ToolbarItemGroup`).
public struct ToolbarItemGroup<Content: View>: View, ToolbarContent {
    public let placement: ToolbarItemPlacement
    public let content: Content

    public init(
        placement: ToolbarItemPlacement = .automatic,
        @ViewBuilder content: () -> Content
    ) {
        self.placement = placement
        self.content = content()
    }

    public var body: some View {
        content
            .controlSize(.small)
            .buttonStyle(.borderless)
    }

    public var toolbarBody: _EmptyToolbarContent {
        _EmptyToolbarContent()
    }
}

extension View {
    /// Populates the toolbar with the specified content.
    public func toolbar<Content: View>(
        @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(spacing: 0) {
            content()
            self
        }
    }
}
