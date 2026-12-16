import AtomicCore

// MARK: - TabViewStyle Protocol & Implementations

public protocol TabViewStyle: Sendable {}

public struct DefaultTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct PageTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct VerticalPageTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct CarouselTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct GroupedTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct SidebarAdaptableTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

public struct TabBarOnlyTabViewStyle: TabViewStyle, Sendable, Equatable {
    public init() {}
}

extension TabViewStyle where Self == DefaultTabViewStyle {
    public static var automatic: DefaultTabViewStyle { DefaultTabViewStyle() }
}

extension TabViewStyle where Self == PageTabViewStyle {
    public static var page: PageTabViewStyle { PageTabViewStyle() }
}

extension TabViewStyle where Self == VerticalPageTabViewStyle {
    public static var verticalPage: VerticalPageTabViewStyle { VerticalPageTabViewStyle() }
}

extension TabViewStyle where Self == CarouselTabViewStyle {
    public static var carousel: CarouselTabViewStyle { CarouselTabViewStyle() }
}

extension TabViewStyle where Self == GroupedTabViewStyle {
    public static var grouped: GroupedTabViewStyle { GroupedTabViewStyle() }
}

extension TabViewStyle where Self == SidebarAdaptableTabViewStyle {
    public static var sidebarAdaptable: SidebarAdaptableTabViewStyle { SidebarAdaptableTabViewStyle() }
}

extension TabViewStyle where Self == TabBarOnlyTabViewStyle {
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

extension View {
    public func tabViewStyle<S: TabViewStyle>(_ style: S) -> some View {
        environment(\.tabViewStyle, style)
    }
}

// MARK: - Tab Content Protocol & Implementations

public protocol TabContent: Sendable {}

public struct AnyTabContent: TabContent, Sendable {
    public init() {}
}

public struct Tab<Content: View>: View {
    public let title: Text
    public let image: Image?
    public let content: Content

    public init<S: StringProtocol>(_ title: S, image: Image? = nil, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.image = image
        self.content = content()
    }

    public init<S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.image = Image(systemName: systemImage)
        self.content = content()
    }

    public var body: AnyView {
        AnyView(content)
    }
}

extension Tab: @unchecked Sendable {}
extension Tab: TabContent {}

public struct TabSection<Content: View>: View {
    public let title: Text
    public let content: Content

    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.title = Text(title)
        self.content = content()
    }

    public var body: AnyView {
        AnyView(content)
    }
}

extension TabSection: @unchecked Sendable {}
extension TabSection: TabContent {}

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
