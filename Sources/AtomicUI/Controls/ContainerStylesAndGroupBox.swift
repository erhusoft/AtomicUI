import AtomicCore

// MARK: - LabelStyle

/// The properties of a label instance being styled (`SwiftUI.LabelStyleConfiguration`).
public struct LabelStyleConfiguration: @unchecked Sendable {
    public let title: AnyView
    public let icon: AnyView

    public init(title: AnyView, icon: AnyView) {
        self.title = title
        self.icon = icon
    }
}

/// A type that applies standard appearance and interaction behavior to all labels within a view hierarchy (`SwiftUI.LabelStyle`).
public protocol LabelStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: LabelStyleConfiguration) -> Self.Body
}

public struct TitleAndIconLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(HStack { configuration.icon; configuration.title })
    }
}

public struct TitleOnlyLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(configuration.title)
    }
}

public struct IconOnlyLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(configuration.icon)
    }
}

public struct ToolbarLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(configuration.icon)
    }
}

public struct DefaultLabelStyle: LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(HStack { configuration.icon; configuration.title })
    }
}

extension LabelStyle where Self == TitleAndIconLabelStyle {
    public static var titleAndIcon: TitleAndIconLabelStyle { TitleAndIconLabelStyle() }
}

extension LabelStyle where Self == TitleOnlyLabelStyle {
    public static var titleOnly: TitleOnlyLabelStyle { TitleOnlyLabelStyle() }
}

extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var iconOnly: IconOnlyLabelStyle { IconOnlyLabelStyle() }
}

extension LabelStyle where Self == DefaultLabelStyle {
    public static var automatic: DefaultLabelStyle { DefaultLabelStyle() }
}

struct LabelStyleKey: EnvironmentKey {
    static let defaultValue: any LabelStyle = DefaultLabelStyle()
}

extension EnvironmentValues {
    public var labelStyle: any LabelStyle {
        get { self[LabelStyleKey.self] }
        set { self[LabelStyleKey.self] = newValue }
    }
}

extension View {
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View {
        environment(\.labelStyle, style)
    }
}

// MARK: - GroupBox and GroupBoxStyle

public struct GroupBoxStyleConfiguration: @unchecked Sendable {
    public let label: AnyView
    public let content: AnyView

    public init(label: AnyView, content: AnyView) {
        self.label = label
        self.content = content
    }
}

public protocol GroupBoxStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: GroupBoxStyleConfiguration) -> Self.Body
}

public struct DefaultGroupBoxStyle: GroupBoxStyle {
    public init() {}

    public func makeBody(configuration: GroupBoxStyleConfiguration) -> AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 8) {
                configuration.label
                configuration.content
            }
        )
    }
}

extension GroupBoxStyle where Self == DefaultGroupBoxStyle {
    public static var automatic: DefaultGroupBoxStyle { DefaultGroupBoxStyle() }
}

struct GroupBoxStyleKey: EnvironmentKey {
    static let defaultValue: any GroupBoxStyle = DefaultGroupBoxStyle()
}

extension EnvironmentValues {
    public var groupBoxStyle: any GroupBoxStyle {
        get { self[GroupBoxStyleKey.self] }
        set { self[GroupBoxStyleKey.self] = newValue }
    }
}

extension View {
    public func groupBoxStyle<S: GroupBoxStyle>(_ style: S) -> some View {
        environment(\.groupBoxStyle, style)
    }
}

public struct GroupBox<LabelContent: View, Content: View>: View {
    public let label: LabelContent
    public let content: Content

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> LabelContent) {
        self.content = content()
        self.label = label()
    }

    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where LabelContent == Text {
        self.label = Text(titleKey)
        self.content = content()
    }

    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where LabelContent == Text {
        self.label = Text(title)
        self.content = content()
    }

    public var body: AnyView {
        AnyView(
            VStack(alignment: .leading) {
                label
                content
            }
        )
    }
}

// MARK: - FormStyle

public struct FormStyleConfiguration: @unchecked Sendable {
    public let content: AnyView

    public init(content: AnyView) {
        self.content = content
    }
}

public protocol FormStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: FormStyleConfiguration) -> Self.Body
}

public struct ColumnsFormStyle: FormStyle {
    public init() {}
    public func makeBody(configuration: FormStyleConfiguration) -> AnyView {
        AnyView(configuration.content)
    }
}

public struct GroupedFormStyle: FormStyle {
    public init() {}
    public func makeBody(configuration: FormStyleConfiguration) -> AnyView {
        AnyView(configuration.content)
    }
}

extension FormStyle where Self == ColumnsFormStyle {
    public static var columns: ColumnsFormStyle { ColumnsFormStyle() }
}

extension FormStyle where Self == GroupedFormStyle {
    public static var grouped: GroupedFormStyle { GroupedFormStyle() }
}

struct FormStyleKey: EnvironmentKey {
    static let defaultValue: any FormStyle = GroupedFormStyle()
}

extension EnvironmentValues {
    public var formStyle: any FormStyle {
        get { self[FormStyleKey.self] }
        set { self[FormStyleKey.self] = newValue }
    }
}

extension View {
    public func formStyle<S: FormStyle>(_ style: S) -> some View {
        environment(\.formStyle, style)
    }
}

// MARK: - LabeledContentStyle

public struct LabeledContentStyleConfiguration: @unchecked Sendable {
    public let label: AnyView
    public let content: AnyView

    public init(label: AnyView, content: AnyView) {
        self.label = label
        self.content = content
    }
}

public protocol LabeledContentStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: LabeledContentStyleConfiguration) -> Self.Body
}

// MARK: - IndexViewStyle

public struct _IndexViewStyleConfiguration: @unchecked Sendable {
    public init() {}
}

public protocol IndexViewStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: _IndexViewStyleConfiguration) -> Self.Body
}

public struct PageIndexViewStyle: IndexViewStyle {
    public init() {}

    public func makeBody(configuration: _IndexViewStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}
