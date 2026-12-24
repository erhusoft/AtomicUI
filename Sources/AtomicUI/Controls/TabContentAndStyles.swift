import AtomicCore

// MARK: - TabViewStyle Protocol & Implementations

@MainActor @preconcurrency public protocol TabViewStyle: Sendable {}

public struct DefaultTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct PageTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct VerticalPageTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct CarouselTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct GroupedTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct SidebarAdaptableTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct TabBarOnlyTabViewStyle: _RemoveGlobalActorIsolation, TabViewStyle, Sendable, Equatable {
    public init() {}
}

nonisolated extension TabViewStyle where Self == DefaultTabViewStyle {
    public static var automatic: DefaultTabViewStyle { DefaultTabViewStyle() }
}

nonisolated extension TabViewStyle where Self == PageTabViewStyle {
    public static var page: PageTabViewStyle { PageTabViewStyle() }
}

nonisolated extension TabViewStyle where Self == VerticalPageTabViewStyle {
    public static var verticalPage: VerticalPageTabViewStyle { VerticalPageTabViewStyle() }
}

nonisolated extension TabViewStyle where Self == CarouselTabViewStyle {
    public static var carousel: CarouselTabViewStyle { CarouselTabViewStyle() }
}

nonisolated extension TabViewStyle where Self == GroupedTabViewStyle {
    public static var grouped: GroupedTabViewStyle { GroupedTabViewStyle() }
}

nonisolated extension TabViewStyle where Self == SidebarAdaptableTabViewStyle {
    public static var sidebarAdaptable: SidebarAdaptableTabViewStyle { SidebarAdaptableTabViewStyle() }
}

nonisolated extension TabViewStyle where Self == TabBarOnlyTabViewStyle {
    public static var tabBarOnly: TabBarOnlyTabViewStyle { TabBarOnlyTabViewStyle() }
}

struct TabViewStyleKey: EnvironmentKey {
    static let defaultValue: any TabViewStyle = DefaultTabViewStyle()
}

extension EnvironmentValues {
    public var tabViewStyle: any TabViewStyle {
        get { self[TabViewStyleKey.self] }
        set { self[TabViewStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func tabViewStyle<S: TabViewStyle>(_ style: S) -> some View {
        environment(\.tabViewStyle, style)
    }
}

// MARK: - Tab Configuration Types

public struct TabBarMinimizeBehavior: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = TabBarMinimizeBehavior(rawValue: "automatic")
    public static let never = TabBarMinimizeBehavior(rawValue: "never")
    public static let onScrollDown = TabBarMinimizeBehavior(rawValue: "onScrollDown")
}

public struct TabRole: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let search = TabRole(rawValue: "search")
}

public struct TabPlacement: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = TabPlacement(rawValue: "automatic")
    public static let sidebarOnly = TabPlacement(rawValue: "sidebarOnly")
    public static let sidebar = TabPlacement(rawValue: "sidebar")
    public static let pinned = TabPlacement(rawValue: "pinned")
    public static let optional = TabPlacement(rawValue: "optional")
}

public struct TabSearchActivation: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let automatic = TabSearchActivation(rawValue: "automatic")
    public static let onSelection = TabSearchActivation(rawValue: "onSelection")
}
