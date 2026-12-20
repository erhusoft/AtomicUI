@_spi(Host) import AtomicCore
import AtomicRender

/// A control for presenting a menu of actions (`SwiftUI.Menu`).
public struct Menu<Label: View, Content: View>: View {
    @Environment(\._actionMenuPresenter) private var presenter: _ActionMenuPresenter?
    @Environment(\.menuStyle) private var style
    @Environment(\.controlSize) private var controlSize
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
        let configuration = MenuStyleConfiguration(label: AnyView(label), content: AnyView(content))
        let styled = AnyView(style.makeBody(configuration: configuration))
        let isBorderless = style is BorderlessButtonMenuStyle
        let metrics = controlSize.popupMetrics
        return ZStack {
            Group {
                if isBorderless {
                    HStack(spacing: 4) {
                        styled
                        Spacer(minLength: 4)
                        Image(systemName: "chevron.down")
                            .font(.system(size: 8.5, weight: .semibold))
                    }
                    .padding(.leading, 3)
                    .padding(.trailing, 7)
                    .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    styled
                        .font(.system(size: metrics.fontSize))
                        .lineLimit(1)
                        .padding(.leading, metrics.titleInset)
                        .padding(.trailing, metrics.chevronSpace)
                        .padding(.bottom, 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: metrics.height)
                        .background(_NativeControlBezel(RenderControl(.pullDownButton, size: controlSize.renderSize)))
                }
            }
            // Inside another menu, this button is read as a submenu of these entries.
            ._menuButton(source) {
                presenter?(source.entries())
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
