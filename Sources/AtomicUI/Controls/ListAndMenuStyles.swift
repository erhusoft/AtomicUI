@_spi(Host) import AtomicCore

// MARK: - ListStyle Protocol & Implementations

/// A specification for the appearance and interaction of a list (`SwiftUI.ListStyle`).
public protocol ListStyle: Sendable {}

public struct PlainListStyle: ListStyle {
    public init() {}
}

/// A style that can give every other row a background.
protocol _AlternatingListStyle { var alternatesRowBackgrounds: Bool { get } }

public struct BorderedListStyle: ListStyle, _AlternatingListStyle {
    let alternatesRowBackgrounds: Bool

    public init() { alternatesRowBackgrounds = false }
    /// Every other row has a background of its own.
    public init(alternatesRowBackgrounds: Bool) { self.alternatesRowBackgrounds = alternatesRowBackgrounds }
}

public struct GroupedListStyle: ListStyle {
    public init() {}
}

public struct InsetListStyle: ListStyle, _AlternatingListStyle {
    let alternatesRowBackgrounds: Bool

    public init() { alternatesRowBackgrounds = false }
    /// Every other row has a background of its own.
    public init(alternatesRowBackgrounds: Bool) { self.alternatesRowBackgrounds = alternatesRowBackgrounds }
}

public struct InsetGroupedListStyle: ListStyle {
    public init() {}
}

public struct SidebarListStyle: ListStyle {
    public init() {}
}

public struct CarouselListStyle: ListStyle {
    public init() {}
}

public struct EllipticalListStyle: ListStyle {
    public init() {}
}

public struct DefaultListStyle: ListStyle {
    public init() {}
}

public struct __UniversalListStyle: ListStyle {
    public init() {}
}

extension ListStyle where Self == PlainListStyle {
    public static var plain: PlainListStyle { PlainListStyle() }
}

extension ListStyle where Self == BorderedListStyle {
    public static var bordered: BorderedListStyle { BorderedListStyle() }
    public static func bordered(alternatesRowBackgrounds: Bool) -> BorderedListStyle {
        BorderedListStyle(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

extension ListStyle where Self == GroupedListStyle {
    public static var grouped: GroupedListStyle { GroupedListStyle() }
}

extension ListStyle where Self == InsetListStyle {
    public static var inset: InsetListStyle { InsetListStyle() }
    public static func inset(alternatesRowBackgrounds: Bool) -> InsetListStyle {
        InsetListStyle(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

extension ListStyle where Self == InsetGroupedListStyle {
    public static var insetGrouped: InsetGroupedListStyle { InsetGroupedListStyle() }
}

extension ListStyle where Self == SidebarListStyle {
    public static var sidebar: SidebarListStyle { SidebarListStyle() }
}

extension ListStyle where Self == DefaultListStyle {
    public static var automatic: DefaultListStyle { DefaultListStyle() }
}

struct ListStyleKey: EnvironmentKey {
    static let defaultValue: any ListStyle = DefaultListStyle()
}

extension EnvironmentValues {
    public var listStyle: any ListStyle {
        get { self[ListStyleKey.self] }
        set { self[ListStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func listStyle<S: ListStyle>(_ style: S) -> some View {
        environment(\.listStyle, style)
    }
}

// MARK: - MenuStyle Protocol & Implementations

public struct MenuStyleConfiguration: @unchecked Sendable {
    /// A type-erased part of the control.
    public typealias Label = AnyView
    /// A type-erased part of the control.
    public typealias Content = AnyView
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    /// What a click on the button does, when the menu opens from its arrow only.
    var primaryAction: (() -> Void)?
    public let label: AnyView
    public let content: AnyView

    public init(label: AnyView, content: AnyView) {
        self.label = label
        self.content = content
    }
}

@MainActor @preconcurrency public protocol MenuStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = MenuStyleConfiguration

    @ViewBuilder func makeBody(configuration: MenuStyleConfiguration) -> Self.Body
}

/// A style of the system, whose button the menu draws by itself.
protocol _SystemMenuStyle: MenuStyle {}

public struct DefaultMenuStyle: _RemoveGlobalActorIsolation, _SystemMenuStyle {
    public init() {}
    public func makeBody(configuration: MenuStyleConfiguration) -> AnyView {
        AnyView(configuration.label)
    }
}

public struct ButtonMenuStyle: _RemoveGlobalActorIsolation, _SystemMenuStyle {
    public init() {}
    public func makeBody(configuration: MenuStyleConfiguration) -> AnyView {
        AnyView(configuration.label)
    }
}

public struct BorderedButtonMenuStyle: _RemoveGlobalActorIsolation, _SystemMenuStyle {
    public init() {}
    public func makeBody(configuration: MenuStyleConfiguration) -> AnyView {
        AnyView(configuration.label)
    }
}

public struct BorderlessButtonMenuStyle: _RemoveGlobalActorIsolation, _SystemMenuStyle {
    public init() {}
    public func makeBody(configuration: MenuStyleConfiguration) -> AnyView {
        AnyView(configuration.label)
    }
}

nonisolated extension MenuStyle where Self == DefaultMenuStyle {
    public static var automatic: DefaultMenuStyle { DefaultMenuStyle() }
}

nonisolated extension MenuStyle where Self == ButtonMenuStyle {
    public static var button: ButtonMenuStyle { ButtonMenuStyle() }
}

nonisolated extension MenuStyle where Self == BorderedButtonMenuStyle {
    public static var borderedButton: BorderedButtonMenuStyle { BorderedButtonMenuStyle() }
}

nonisolated extension MenuStyle where Self == BorderlessButtonMenuStyle {
    public static var borderlessButton: BorderlessButtonMenuStyle { BorderlessButtonMenuStyle() }
}

struct MenuStyleKey: EnvironmentKey {
    static let defaultValue: any MenuStyle = DefaultMenuStyle()
}

extension EnvironmentValues {
    public var menuStyle: any MenuStyle {
        get { self[MenuStyleKey.self] }
        set { self[MenuStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func menuStyle<S: MenuStyle>(_ style: S) -> some View {
        environment(\.menuStyle, style)
    }

    /// Shows or hides the arrow of the menus in this view.
    public func menuIndicator(_ visibility: Visibility) -> some View {
        environment(\.menuIndicatorVisibility, visibility)
            .environment(\._hidesMenuIndicator, visibility == .hidden)
    }
}

private struct MenuIndicatorVisibilityKey: EnvironmentKey {
    static let defaultValue = Visibility.automatic
}

extension EnvironmentValues {
    public internal(set) var menuIndicatorVisibility: Visibility {
        get { self[MenuIndicatorVisibilityKey.self] }
        set { self[MenuIndicatorVisibilityKey.self] = newValue }
    }
}

// MARK: - MenuButtonStyle Protocol & Implementations

public struct _MenuButtonStyleConfiguration: @unchecked Sendable {
    public init() {}
}

public protocol MenuButtonStyle: Sendable {}

public struct DefaultMenuButtonStyle: MenuButtonStyle {
    public init() {}
}

public struct BorderlessButtonMenuButtonStyle: MenuButtonStyle {
    public init() {}
}

public struct PullDownMenuButtonStyle: MenuButtonStyle {
    public init() {}
}

public struct BorderlessPullDownMenuButtonStyle: MenuButtonStyle {
    public init() {}
}

public struct _TexturedPullDownMenuButtonStyle: MenuButtonStyle {
    public init() {}
}

// MARK: - MenuBarExtraStyle Protocol & Implementations

public protocol MenuBarExtraStyle: Sendable {}

extension AutomaticMenuBarExtraStyle: MenuBarExtraStyle {}

public struct WindowMenuBarExtraStyle: MenuBarExtraStyle, Sendable, Equatable {
    public init() {}
}

public struct PullDownMenuBarExtraStyle: MenuBarExtraStyle, Sendable, Equatable {
    public init() {}
}

extension MenuBarExtraStyle where Self == AutomaticMenuBarExtraStyle {
    public static var automatic: AutomaticMenuBarExtraStyle { AutomaticMenuBarExtraStyle() }
}

extension MenuBarExtraStyle where Self == WindowMenuBarExtraStyle {
    public static var window: WindowMenuBarExtraStyle { WindowMenuBarExtraStyle() }
}

extension MenuBarExtraStyle where Self == PullDownMenuBarExtraStyle {
    public static var menu: PullDownMenuBarExtraStyle { PullDownMenuBarExtraStyle() }
}
