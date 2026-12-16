import AtomicCore

/// Visibility options for columns in a navigation split view (`SwiftUI.NavigationSplitViewVisibility`).
public struct NavigationSplitViewVisibility: Equatable, Hashable, Sendable {
    public enum Kind: Equatable, Hashable, Sendable {
        case automatic
        case all
        case doubleColumn
        case detailOnly
    }

    public let kind: Kind

    public init(kind: Kind) {
        self.kind = kind
    }

    public static let automatic = NavigationSplitViewVisibility(kind: .automatic)
    public static let all = NavigationSplitViewVisibility(kind: .all)
    public static let doubleColumn = NavigationSplitViewVisibility(kind: .doubleColumn)
    public static let detailOnly = NavigationSplitViewVisibility(kind: .detailOnly)
}

/// A view that presents views in two or three columns (`SwiftUI.NavigationSplitView`).
public struct NavigationSplitView<Sidebar: View, Content: View, Detail: View>: View {
    public let sidebar: Sidebar
    public let content: Content
    public let detail: Detail

    /// Creates a three-column navigation split view.
    public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder content: () -> Content,
        @ViewBuilder detail: () -> Detail
    ) {
        self.sidebar = sidebar()
        self.content = content()
        self.detail = detail()
    }

    public var body: some View {
        HStack(spacing: 0) {
            sidebar
                .frame(width: 220)
            content
                .frame(width: 260)
            detail
                .frame(width: 570)
        }
    }
}

extension NavigationSplitView where Content == EmptyView {
    /// Creates a two-column navigation split view.
    public init(
        @ViewBuilder sidebar: () -> Sidebar,
        @ViewBuilder detail: () -> Detail
    ) {
        self.sidebar = sidebar()
        self.content = EmptyView()
        self.detail = detail()
    }
}
