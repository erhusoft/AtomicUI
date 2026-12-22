@_spi(Host) import AtomicCore
import AtomicRender

/// A control for presenting a menu of actions (`SwiftUI.Menu`).
public struct Menu<Label: View, Content: View>: View {
    @Environment(\._actionMenuPresenter) private var presenter: _ActionMenuPresenter?
    @Environment(\.menuStyle) private var style
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._isInToolbar) private var isInToolbar
    @Environment(\.menuIndicatorVisibility) private var indicator
    @State private var source = _MenuSource()
    @State private var isPressed = false
    @State private var isHovered = false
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
        // In a toolbar the default style is an icon and a small arrow without a border, as SwiftUI draws it.
        let isAutomaticToolbarMenu = isInToolbar && style is DefaultMenuStyle
        let isBorderless = style is BorderlessButtonMenuStyle || isAutomaticToolbarMenu
        let metrics = controlSize.popupMetrics
        let dark = colorScheme == .dark
        let borderlessHighlight = isPressed
            ? Color(white: dark ? 1 : 0, opacity: dark ? 0.16 : 0.10)
            : (isHovered && !isAutomaticToolbarMenu
                ? Color(white: dark ? 1 : 0, opacity: dark ? 0.08 : 0.05) : Color.clear)
        return ZStack {
            Group {
                if isBorderless {
                    // The arrow sits small and close to the label, as in SwiftUI's toolbars.
                    HStack(spacing: 3) {
                        styled
                        Spacer(minLength: 0)
                        if indicator != .hidden {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .semibold))
                        }
                    }
                    .foregroundStyle(isAutomaticToolbarMenu ? HierarchicalShapeStyle.secondary : .primary)
                    .padding(.leading, 2)
                    .padding(.trailing, indicator == .hidden ? 2 : 7)
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 5).fill(borderlessHighlight))
                } else {
                    styled
                        .font(.system(size: metrics.fontSize))
                        .lineLimit(1)
                        .padding(.leading, metrics.titleInset)
                        .padding(.trailing, metrics.chevronSpace)
                        .padding(.bottom, 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: metrics.height)
                        .background(
                            _NativeControlBezel(RenderControl(
                                .pullDownButton, size: controlSize.renderSize, isPressed: isPressed))
                        )
                }
            }
            .onHover { isHovered = $0 }
            // Inside another menu, this button is read as a submenu of these entries.
            ._menuButton(source, pressing: { isPressed = $0 }) {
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
