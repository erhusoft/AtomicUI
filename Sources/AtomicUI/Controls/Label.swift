@_spi(Host) import AtomicCore

/// A standard label for user interface items, consisting of an icon with a title (`SwiftUI.Label`).
public struct Label<Title: View, Icon: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.labelStyle) private var style
    @Environment(\._isInToolbar) private var isInToolbar
    @Environment(\._isInMenu) private var isInMenu
    @Environment(\._listLabel) private var listLook

    let title: Title
    let icon: Icon
    /// The style that draws the label it was made from, if a style made it.
    private var styleInUse: Any.Type?

    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }

    public init(_ titleKey: LocalizedStringKey, systemImage name: String) where Title == Text, Icon == Image {
        self.init { Text(titleKey) } icon: { Image(systemName: name) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage name: String) where Title == Text, Icon == Image {
        self.init { Text(title) } icon: { Image(systemName: name) }
    }

    public init(_ titleKey: LocalizedStringKey, image name: String) where Title == Text, Icon == Image {
        self.init { Text(titleKey) } icon: { Image(name) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image name: String) where Title == Text, Icon == Image {
        self.init { Text(title) } icon: { Image(name) }
    }

    /// The label a style is given, to draw it with something around (`SwiftUI.Label.init(_:)`).
    public init(_ configuration: LabelStyleConfiguration)
    where Title == LabelStyleConfiguration.Title, Icon == LabelStyleConfiguration.Icon {
        self.title = configuration.title
        self.icon = configuration.icon
        self.styleInUse = configuration.styleInUse
    }

    public var body: AnyView {
        // In a window's toolbar a label shows its icon only, as SwiftUI's does; `.labelStyle(.titleAndIcon)` opts out.
        var configuration = LabelStyleConfiguration(title: AnyView(title), icon: AnyView(icon))
        let style: any LabelStyle = styleInUse == type(of: style) ? DefaultLabelStyle() : style
        configuration.styleInUse = type(of: style)
        // Without an icon the title is where the icon would be.
        configuration.listLook = Icon.self == EmptyView.self ? nil : listLook
        // An item of a menu shows its title only, unless a style says otherwise.
        if isInMenu {
            let shown = style is DefaultLabelStyle ? AnyView(TitleOnlyLabelStyle().makeBody(configuration: configuration))
                : AnyView(style.makeBody(configuration: configuration))
            return AnyView(shown._menuText())
        }
        if isInToolbar, style is DefaultLabelStyle {
            return AnyView(IconOnlyLabelStyle().makeBody(configuration: configuration))
        }
        return AnyView(style.makeBody(configuration: configuration))
    }
}
