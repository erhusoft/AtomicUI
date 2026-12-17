import AtomicCore

/// A control for presenting a menu of actions (`SwiftUI.Menu`).
public struct Menu<Label: View, Content: View>: View {
    @Environment(\._optionMenuPresenter) private var presenter: _OptionMenuPresenter?
    @State private var source = _MenuSource()
    public let label: Label
    public let content: Content

    public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.content = content()
        self.label = label()
    }

    public init(
        _ titleKey: String,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.label = Text(titleKey)
        self.content = content()
    }

    public var body: some View {
        let presenter = self.presenter
        let source = self.source
        return ZStack {
            HStack(spacing: 6) {
                label
                Text("⌵")
                    .font(.system(size: 10, weight: .bold))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 5)
                        .fill(palette.subtle)
                }
            )
            ._onPress {
                let items = source.items()
                presenter?(items.map(\.title), nil) { index in
                    if items.indices.contains(index) {
                        items[index].action()
                    }
                }
            }
            // The buttons live here, unseen, so that they keep their state and their actions.
            VStack {
                content
            }
            ._menuSource(source)
        }
    }
}

/// Keeps the items of a context menu with their view.
private struct _ContextMenu<Items: View>: ViewModifier {
    @State private var source = _MenuSource()
    let items: Items

    func body(content: Content) -> some View {
        content
            // The buttons live here, unseen, as those of a `Menu` do.
            .background(VStack { items }._menuSource(source))
            ._contextMenu(source)
    }
}

extension View {
    /// Opens a menu of actions on a secondary click on this view.
    public func contextMenu<MenuItems: View>(@ViewBuilder menuItems: () -> MenuItems) -> some View {
        modifier(_ContextMenu(items: menuItems()))
    }
}
