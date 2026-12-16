import AtomicCore

/// A standard label for user interface items, consisting of an icon with a title (`SwiftUI.Label`).
public struct Label<Title: View, Icon: View>: View {
    public typealias Body = HStack<TupleView<(Icon, Title)>>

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

    public var body: HStack<TupleView<(Icon, Title)>> {
        HStack {
            icon
            title
        }
    }
}
