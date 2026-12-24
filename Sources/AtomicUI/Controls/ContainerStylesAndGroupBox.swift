@_spi(Host) import AtomicCore
#if os(macOS)
import class AppKit.NSToolbar
#endif

// MARK: - LabelStyle

/// The properties of a label instance being styled (`SwiftUI.LabelStyleConfiguration`).
public struct LabelStyleConfiguration: @unchecked Sendable {
    /// A type-erased part of the control.
    public typealias Title = AnyView
    /// A type-erased part of the control.
    public typealias Icon = AnyView
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    /// How the list it is in wants it, if it is in one.
    var listLook: _ListLabelLook?
    public let title: AnyView
    public let icon: AnyView

    public init(title: AnyView, icon: AnyView) {
        self.title = title
        self.icon = icon
    }

    /// The icon beside the title, which is the one that is read.
    var silentIcon: some View { icon.accessibilityHidden(true) }

    /// The title. In a list, the line under the row starts where it does.
    @ViewBuilder var linedTitle: some View {
        if listLook == nil { title } else { title.alignmentGuide(.listRowSeparatorLeading) { $0[.leading] } }
    }

    /// The icon alone, which is read as the title.
    var titledIcon: AnyView { AnyView(icon._accessibilityLabel(from: title)) }
}

/// A type that applies standard appearance and interaction behavior to all labels within a view hierarchy (`SwiftUI.LabelStyle`).
@MainActor @preconcurrency public protocol LabelStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = LabelStyleConfiguration

    @ViewBuilder func makeBody(configuration: LabelStyleConfiguration) -> Self.Body
}

public struct TitleAndIconLabelStyle: _RemoveGlobalActorIsolation, LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(HStack(alignment: ._capitalCenter) {
            configuration.silentIcon
            // The lines of a title start together beside its icon, whatever the alignment around.
            configuration.linedTitle.multilineTextAlignment(.leading)
        })
    }
}

public struct TitleOnlyLabelStyle: _RemoveGlobalActorIsolation, LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        AnyView(configuration.title)
    }
}

public struct IconOnlyLabelStyle: _RemoveGlobalActorIsolation, LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        configuration.titledIcon
    }
}

public struct ToolbarLabelStyle: _RemoveGlobalActorIsolation, LabelStyle, Hashable {
    private enum Kind: Hashable { case automatic, titleAndIcon, titleOnly, iconOnly }
    private var kind = Kind.automatic

    public init() {}
    private init(_ kind: Kind) { self.kind = kind }

    public static let automatic = ToolbarLabelStyle(.automatic)
    public static let titleAndIcon = ToolbarLabelStyle(.titleAndIcon)
    public static let titleOnly = ToolbarLabelStyle(.titleOnly)
    public static let iconOnly = ToolbarLabelStyle(.iconOnly)

    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        switch kind {
        case .automatic, .iconOnly: return configuration.titledIcon
        case .titleOnly: return AnyView(configuration.title)
        case .titleAndIcon: return AnyView(VStack(spacing: 2) { configuration.silentIcon; configuration.title })
        }
    }

    #if os(macOS)
    /// What a native toolbar shows of its items.
    var displayMode: AppKit.NSToolbar.DisplayMode {
        switch kind {
        case .automatic: .default
        case .titleAndIcon: .iconAndLabel
        case .titleOnly: .labelOnly
        case .iconOnly: .iconOnly
        }
    }
    #endif
}

public struct DefaultLabelStyle: _RemoveGlobalActorIsolation, LabelStyle {
    public init() {}
    public func makeBody(configuration: LabelStyleConfiguration) -> AnyView {
        guard let look = configuration.listLook else {
            return AnyView(HStack(alignment: ._capitalCenter) {
                configuration.silentIcon
                configuration.title.multilineTextAlignment(.leading)
            })
        }
        return AnyView(HStack(alignment: ._capitalCenter, spacing: look.gap) {
            configuration.silentIcon.modifier(_ListIcon(look: look))
            configuration.linedTitle
        })
    }
}

/// The icon of a label in a list, in the column of the icons and with their color unless it has its own.
private struct _ListIcon: _RemoveGlobalActorIsolation, ViewModifier {
    let look: _ListLabelLook
    @Environment(\._hasForegroundStyle) private var hasOwn
    @Environment(\._tint) private var tint

    func body(content: Content) -> some View {
        let color = look.tint ?? (look.takesTint ? tint : nil) ?? .accentColor
        content
            .transformEnvironment(\.foregroundStyle) { if !hasOwn { $0 = AnyShapeStyle(color.opacity(look.opacity)) } }
            .frame(width: look.column)
    }
}

nonisolated extension LabelStyle where Self == TitleAndIconLabelStyle {
    public static var titleAndIcon: TitleAndIconLabelStyle { TitleAndIconLabelStyle() }
}

nonisolated extension LabelStyle where Self == TitleOnlyLabelStyle {
    public static var titleOnly: TitleOnlyLabelStyle { TitleOnlyLabelStyle() }
}

nonisolated extension LabelStyle where Self == IconOnlyLabelStyle {
    public static var iconOnly: IconOnlyLabelStyle { IconOnlyLabelStyle() }
}

nonisolated extension LabelStyle where Self == DefaultLabelStyle {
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

nonisolated extension View {
    public func labelStyle<S: LabelStyle>(_ style: S) -> some View {
        environment(\.labelStyle, style)
    }
}

// MARK: - GroupBox and GroupBoxStyle

public struct GroupBoxStyleConfiguration: @unchecked Sendable {
    /// A type-erased part of the control.
    public typealias Label = AnyView
    /// A type-erased part of the control.
    public typealias Content = AnyView
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    public let label: AnyView
    public let content: AnyView
    /// False when the group box was made without a label, so that a style leaves no room for one.
    let hasLabel: Bool

    public init(label: AnyView, content: AnyView) {
        self.init(label: label, content: content, hasLabel: true)
    }

    init(label: AnyView, content: AnyView, hasLabel: Bool) {
        self.label = label
        self.content = content
        self.hasLabel = hasLabel
    }
}

@MainActor @preconcurrency public protocol GroupBoxStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = GroupBoxStyleConfiguration

    @ViewBuilder func makeBody(configuration: GroupBoxStyleConfiguration) -> Self.Body
}

public struct DefaultGroupBoxStyle: _RemoveGlobalActorIsolation, GroupBoxStyle {
    public init() {}

    /// The label above, and the content in a rounded box that hugs its content, as on macOS 15.
    public func makeBody(configuration: GroupBoxStyleConfiguration) -> AnyView {
        AnyView(_MacGroupBox(configuration: configuration)._standardSpacing()._accessibilityContainer(.group))
    }
}

private struct _MacGroupBox: _RemoveGlobalActorIsolation, View {
    let configuration: GroupBoxStyleConfiguration
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._formLayout) private var form
    @Namespace private var pair

    var body: some View {
        let dark = colorScheme == .dark
        let fill = dark ? Color(white: 1, opacity: 0.05) : Color(white: 0, opacity: 0.03)
        let border = dark ? Color(white: 1, opacity: 0.10) : Color(white: 0, opacity: 0.05)
        VStack(alignment: .leading, spacing: 3) {
            if configuration.hasLabel {
                configuration.label
                    .font(.subheadline)
                    .padding(.leading, 10)
                    ._accessibility(.heading) { $0.links = [.label(_NamespacedID(0, in: pair))] }
            }
            VStack(alignment: .leading) {
                configuration.content
            }
            ._accessibility { if configuration.hasLabel { $0.links = [.content(_NamespacedID(0, in: pair))] } }
            // The rows of a form have their own margins.
            .padding(form == .grouped ? 0 : 5)
            .background(RoundedRectangle(cornerRadius: 5).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 4.5).stroke(border, lineWidth: 1).padding(0.5))
        }
    }
}

nonisolated extension GroupBoxStyle where Self == DefaultGroupBoxStyle {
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

nonisolated extension View {
    public func groupBoxStyle<S: GroupBoxStyle>(_ style: S) -> some View {
        environment(\.groupBoxStyle, style)
    }
}

/// A box that groups related content under an optional label (`SwiftUI.GroupBox`).
///
/// The group box is drawn by the `groupBoxStyle` of its environment.
public struct GroupBox<Label: View, Content: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.groupBoxStyle) private var style: any GroupBoxStyle
    public let label: Label
    public let content: Content
    private let hasLabel: Bool
    /// The style that draws the group box it was made from, if a style made it.
    private var styleInUse: Any.Type?

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
        self.hasLabel = true
    }

    /// A group box with a label view (`GroupBox(label:content:)`).
    public init(label: Label, @ViewBuilder content: () -> Content) {
        self.content = content()
        self.label = label
        self.hasLabel = true
    }

    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(titleKey)
        self.content = content()
        self.hasLabel = true
    }

    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where Label == Text {
        self.label = Text(title)
        self.content = content()
        self.hasLabel = true
    }

    public var body: AnyView {
        var configuration = GroupBoxStyleConfiguration(
            label: AnyView(label), content: AnyView(content), hasLabel: hasLabel)
        let style: any GroupBoxStyle = styleInUse == type(of: style) ? DefaultGroupBoxStyle() : style
        configuration.styleInUse = type(of: style)
        func open<S: GroupBoxStyle>(_ style: S) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
        return _openExistential(style, do: open)
    }
}

extension GroupBox where Label == GroupBoxStyleConfiguration.Label, Content == GroupBoxStyleConfiguration.Content {
    /// The group box a style is given, to draw it with something around (`SwiftUI.GroupBox.init(_:)`).
    public init(_ configuration: GroupBoxStyleConfiguration) {
        self.label = configuration.label
        self.content = configuration.content
        self.hasLabel = configuration.hasLabel
        self.styleInUse = configuration.styleInUse
    }
}

extension GroupBox where Label == EmptyView {
    /// A group box with no label.
    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
        self.label = EmptyView()
        self.hasLabel = false
    }
}

// MARK: - FormStyle

public struct FormStyleConfiguration: @unchecked Sendable {
    /// A type-erased part of the control.
    public typealias Content = AnyView
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    public let content: AnyView

    public init(content: AnyView) {
        self.content = content
    }
}

@MainActor @preconcurrency public protocol FormStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = FormStyleConfiguration

    @ViewBuilder func makeBody(configuration: FormStyleConfiguration) -> Self.Body
}

public struct ColumnsFormStyle: _RemoveGlobalActorIsolation, FormStyle {
    public init() {}
    public func makeBody(configuration: FormStyleConfiguration) -> AnyView {
        AnyView(configuration.content)
    }
}

public struct GroupedFormStyle: _RemoveGlobalActorIsolation, FormStyle {
    public init() {}
    public func makeBody(configuration: FormStyleConfiguration) -> AnyView {
        AnyView(configuration.content)
    }
}

nonisolated extension FormStyle where Self == ColumnsFormStyle {
    public static var columns: ColumnsFormStyle { ColumnsFormStyle() }
}

nonisolated extension FormStyle where Self == GroupedFormStyle {
    public static var grouped: GroupedFormStyle { GroupedFormStyle() }
}

struct FormStyleKey: EnvironmentKey {
    static let defaultValue: any FormStyle = AutomaticFormStyle()
}

extension EnvironmentValues {
    public var formStyle: any FormStyle {
        get { self[FormStyleKey.self] }
        set { self[FormStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func formStyle<S: FormStyle>(_ style: S) -> some View {
        environment(\.formStyle, style)
    }
}

// MARK: - LabeledContentStyle

public struct LabeledContentStyleConfiguration: @unchecked Sendable {
    /// A type-erased part of the control.
    public typealias Label = AnyView
    /// A type-erased part of the control.
    public typealias Content = AnyView
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    public let label: AnyView
    public let content: AnyView

    public init(label: AnyView, content: AnyView) {
        self.label = label
        self.content = content
    }
}

@MainActor @preconcurrency public protocol LabeledContentStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = LabeledContentStyleConfiguration

    @ViewBuilder func makeBody(configuration: LabeledContentStyleConfiguration) -> Self.Body
}

// MARK: - IndexViewStyle

public struct _IndexViewStyleConfiguration: @unchecked Sendable {
    public init() {}
}

public protocol IndexViewStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = _IndexViewStyleConfiguration

    @ViewBuilder func makeBody(configuration: _IndexViewStyleConfiguration) -> Self.Body
}

public struct PageIndexViewStyle: IndexViewStyle {
    public init() {}

    public func makeBody(configuration: _IndexViewStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}
