import AtomicCore

// MARK: - NavigationSplitViewStyle Protocol & Implementations

public struct NavigationSplitViewStyleConfiguration: @unchecked Sendable {
    public init() {}
}

@MainActor @preconcurrency public protocol NavigationSplitViewStyle: Sendable {}

public struct BalancedNavigationSplitViewStyle: _RemoveGlobalActorIsolation, NavigationSplitViewStyle, Sendable, Equatable {
    public init() {}
}

public struct ProminentDetailNavigationSplitViewStyle: _RemoveGlobalActorIsolation, NavigationSplitViewStyle, Sendable, Equatable {
    public init() {}
}

extension AutomaticNavigationSplitViewStyle: NavigationSplitViewStyle {}

nonisolated extension NavigationSplitViewStyle where Self == AutomaticNavigationSplitViewStyle {
    public static var automatic: AutomaticNavigationSplitViewStyle { AutomaticNavigationSplitViewStyle() }
}

nonisolated extension NavigationSplitViewStyle where Self == BalancedNavigationSplitViewStyle {
    public static var balanced: BalancedNavigationSplitViewStyle { BalancedNavigationSplitViewStyle() }
}

nonisolated extension NavigationSplitViewStyle where Self == ProminentDetailNavigationSplitViewStyle {
    public static var prominentDetail: ProminentDetailNavigationSplitViewStyle { ProminentDetailNavigationSplitViewStyle() }
}

struct NavigationSplitViewStyleKey: EnvironmentKey {
    static let defaultValue: any NavigationSplitViewStyle = AutomaticNavigationSplitViewStyle()
}

extension EnvironmentValues {
    public var navigationSplitViewStyle: any NavigationSplitViewStyle {
        get { self[NavigationSplitViewStyleKey.self] }
        set { self[NavigationSplitViewStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func navigationSplitViewStyle<S: NavigationSplitViewStyle>(_ style: S) -> some View {
        environment(\.navigationSplitViewStyle, style)
    }
}

// MARK: - NavigationViewStyle Protocol & Implementations

public struct _NavigationViewStyleConfiguration: @unchecked Sendable {
    public init() {}
}

public protocol NavigationViewStyle: Sendable {}

public struct DefaultNavigationViewStyle: NavigationViewStyle, Sendable, Equatable {
    public init() {}
}

public struct StackNavigationViewStyle: NavigationViewStyle, Sendable, Equatable {
    public init() {}
}

public struct ColumnNavigationViewStyle: NavigationViewStyle, Sendable, Equatable {
    public init() {}
}

public struct DoubleColumnNavigationViewStyle: NavigationViewStyle, Sendable, Equatable {
    public init() {}
}

extension NavigationViewStyle where Self == DefaultNavigationViewStyle {
    public static var automatic: DefaultNavigationViewStyle { DefaultNavigationViewStyle() }
}

extension NavigationViewStyle where Self == StackNavigationViewStyle {
    public static var stack: StackNavigationViewStyle { StackNavigationViewStyle() }
}

extension NavigationViewStyle where Self == ColumnNavigationViewStyle {
    public static var columns: ColumnNavigationViewStyle { ColumnNavigationViewStyle() }
}

extension NavigationViewStyle where Self == DoubleColumnNavigationViewStyle {
    public static var doubleColumn: DoubleColumnNavigationViewStyle { DoubleColumnNavigationViewStyle() }
}

struct NavigationViewStyleKey: EnvironmentKey {
    static let defaultValue: any NavigationViewStyle = DefaultNavigationViewStyle()
}

extension EnvironmentValues {
    public var navigationViewStyle: any NavigationViewStyle {
        get { self[NavigationViewStyleKey.self] }
        set { self[NavigationViewStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func navigationViewStyle<S: NavigationViewStyle>(_ style: S) -> some View {
        environment(\.navigationViewStyle, style)
    }
}

// MARK: - NavigationTransition Protocol & Implementations

public protocol NavigationTransition: Sendable {}

extension AutomaticNavigationTransition: NavigationTransition {}

extension NavigationTransition where Self == AutomaticNavigationTransition {
    /// The transition of the system (`SwiftUI.NavigationTransition.automatic`).
    public static var automatic: AutomaticNavigationTransition { AutomaticNavigationTransition() }
}

public struct ZoomNavigationTransition: NavigationTransition, Sendable, Equatable {
    public init() {}
}

public struct _NavigationTransitionInputs: Sendable {
    public init() {}
}

public struct _NavigationTransitionOutputs: Sendable {
    public init() {}
}

// MARK: - MatchedTransitionSourceConfiguration Protocol & Implementations

public protocol MatchedTransitionSourceConfiguration: Sendable {}

public struct EmptyMatchedTransitionSourceConfiguration: MatchedTransitionSourceConfiguration, Sendable, Equatable {
    public init() {}
}

public struct _ResolvedMatchedTransitionSourceConfiguration: Sendable, Equatable {
    public init() {}
}
