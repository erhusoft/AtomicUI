import AtomicCore

/// A standard label for user interface items, consisting of an icon with a title (`SwiftUI.Label`).
public struct Label<Title: View, Icon: View>: View {
    @Environment(\.labelStyle) private var style
    @Environment(\._isInToolbar) private var isInToolbar

    private let title: Title
    private let icon: Icon

    public init(@ViewBuilder title: () -> Title, @ViewBuilder icon: () -> Icon) {
        self.title = title()
        self.icon = icon()
    }

    public init(_ titleKey: String, systemImage name: String) where Title == Text, Icon == Image {
        self.title = Text(titleKey)
        self.icon = Image(systemName: name)
    }

    public var body: AnyView {
        // In a window's toolbar a label shows its icon only, as SwiftUI's does; `.labelStyle(.titleAndIcon)` opts out.
        let configuration = LabelStyleConfiguration(title: AnyView(title), icon: AnyView(icon))
        if isInToolbar, style is DefaultLabelStyle {
            return AnyView(IconOnlyLabelStyle().makeBody(configuration: configuration))
        }
        return AnyView(style.makeBody(configuration: configuration))
    }
}
