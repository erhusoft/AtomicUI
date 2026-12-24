import Foundation
import AtomicCore

/// The placement of a tab bar within a view hierarchy.
public struct TabBarPlacement: Hashable, Sendable {
    private enum PlacementKind: Hashable, Sendable {
        case topBar
        case sidebar
        case bottomBar
        case ornament
        case pageIndicator
    }

    private let kind: PlacementKind

    private init(kind: PlacementKind) {
        self.kind = kind
    }

    /// Tab bar placed in the top bar.
    public static let topBar: TabBarPlacement = TabBarPlacement(kind: .topBar)

    /// Tab bar placed in a sidebar.
    public static let sidebar: TabBarPlacement = TabBarPlacement(kind: .sidebar)

    /// Tab bar placed in a bottom bar.
    public static let bottomBar: TabBarPlacement = TabBarPlacement(kind: .bottomBar)

    /// Tab bar placed as a floating ornament.
    public static let ornament: TabBarPlacement = TabBarPlacement(kind: .ornament)

    /// Tab bar represented as a page indicator.
    public static let pageIndicator: TabBarPlacement = TabBarPlacement(kind: .pageIndicator)

    public static func == (a: TabBarPlacement, b: TabBarPlacement) -> Bool {
        a.kind == b.kind
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
    }
}

/// An adaptable placement for tab bars across varying window or device sizes.
public struct AdaptableTabBarPlacement: Hashable, Sendable {
    private enum PlacementKind: Hashable, Sendable {
        case automatic
        case tabBar
        case sidebar
    }

    private let kind: PlacementKind

    private init(kind: PlacementKind) {
        self.kind = kind
    }

    /// Automatically chosen tab bar placement based on container size.
    public static let automatic: AdaptableTabBarPlacement = AdaptableTabBarPlacement(kind: .automatic)

    /// Fixed tab bar presentation.
    public static let tabBar: AdaptableTabBarPlacement = AdaptableTabBarPlacement(kind: .tabBar)

    /// Sidebar presentation where supported.
    public static let sidebar: AdaptableTabBarPlacement = AdaptableTabBarPlacement(kind: .sidebar)

    public static func == (a: AdaptableTabBarPlacement, b: AdaptableTabBarPlacement) -> Bool {
        a.kind == b.kind
    }

    public func hash(into hasher: inout Hasher) {
        hasher.combine(kind)
    }
}

/// The placement for bottom accessories attached to a TabView.
public enum TabViewBottomAccessoryPlacement: Hashable, Sendable {
    case inline
    case expanded

    public static func == (a: TabViewBottomAccessoryPlacement, b: TabViewBottomAccessoryPlacement) -> Bool {
        switch (a, b) {
        case (.inline, .inline), (.expanded, .expanded):
            return true
        default:
            return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .inline:
            hasher.combine(0)
        case .expanded:
            hasher.combine(1)
        }
    }
}

private struct TabViewBottomAccessoryPlacementKey: EnvironmentKey {
    static let defaultValue: TabViewBottomAccessoryPlacement? = nil
}

extension EnvironmentValues {
    /// The placement for bottom accessory content in the tab view.
    public var tabViewBottomAccessoryPlacement: TabViewBottomAccessoryPlacement? {
        get { self[TabViewBottomAccessoryPlacementKey.self] }
        set { self[TabViewBottomAccessoryPlacementKey.self] = newValue }
    }
}

/// The platform for which a preview is rendered.
public enum PreviewPlatform: Hashable, Sendable {
    case iOS
    case macOS
    case tvOS
    case watchOS

    public static func == (a: PreviewPlatform, b: PreviewPlatform) -> Bool {
        switch (a, b) {
        case (.iOS, .iOS), (.macOS, .macOS), (.tvOS, .tvOS), (.watchOS, .watchOS):
            return true
        default:
            return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .iOS:
            hasher.combine(0)
        case .macOS:
            hasher.combine(1)
        case .tvOS:
            hasher.combine(2)
        case .watchOS:
            hasher.combine(3)
        }
    }
}

/// The affinity used to resolve ambiguous text selection positions.
public enum TextSelectionAffinity: Hashable, Sendable {
    case automatic
    case upstream
    case downstream

    public static func == (a: TextSelectionAffinity, b: TextSelectionAffinity) -> Bool {
        switch (a, b) {
        case (.automatic, .automatic), (.upstream, .upstream), (.downstream, .downstream):
            return true
        default:
            return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .automatic:
            hasher.combine(0)
        case .upstream:
            hasher.combine(1)
        case .downstream:
            hasher.combine(2)
        }
    }
}

private struct TextSelectionAffinityKey: EnvironmentKey {
    static let defaultValue: TextSelectionAffinity = .automatic
}

extension EnvironmentValues {
    /// The text selection affinity configuration in the environment.
    public var textSelectionAffinity: TextSelectionAffinity {
        get { self[TextSelectionAffinityKey.self] }
        set { self[TextSelectionAffinityKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the text selection affinity for text within this view hierarchy.
    public func textSelectionAffinity(_ affinity: TextSelectionAffinity) -> some View {
        environment(\.textSelectionAffinity, affinity)
    }
}

/// The animation mode for automatic scroll view position updates.
public enum _ScrollViewAnimationMode: Hashable, Sendable {
    case never
    case discreteChanges
    case always

    public static func == (a: _ScrollViewAnimationMode, b: _ScrollViewAnimationMode) -> Bool {
        switch (a, b) {
        case (.never, .never), (.discreteChanges, .discreteChanges), (.always, .always):
            return true
        default:
            return false
        }
    }

    public func hash(into hasher: inout Hasher) {
        switch self {
        case .never:
            hasher.combine(0)
        case .discreteChanges:
            hasher.combine(1)
        case .always:
            hasher.combine(2)
        }
    }
}

private struct ScrollViewAnimationTransactionKey: TransactionKey {
    static let defaultValue: _ScrollViewAnimationMode = .never
}

extension Transaction {
    /// Specifies how scroll views animate when reacting to this transaction.
    public var _scrollViewAnimates: _ScrollViewAnimationMode {
        get { self[ScrollViewAnimationTransactionKey.self] }
        set { self[ScrollViewAnimationTransactionKey.self] = newValue }
    }
}
