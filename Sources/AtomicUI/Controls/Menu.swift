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

    /// What a click on the button does, when the menu opens from its arrow only.
    private var primaryAction: (() -> Void)?
    /// The style that draws the menu it was made from, if a style made it.
    private var styleInUse: Any.Type?

    public init(@ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.content = content()
        self.label = label()
    }

    /// A menu that opens from its arrow, or by holding it, and does `primaryAction` when it is clicked
    /// (`SwiftUI.Menu.init(content:label:primaryAction:)`).
    public init(
        @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label, primaryAction: @escaping () -> Void
    ) {
        self.init(content: content, label: label)
        self.primaryAction = primaryAction
    }

    /// The menu a style is given, to draw it with something around (`SwiftUI.Menu.init(_:)`).
    public init(_ configuration: MenuStyleConfiguration)
    where Label == MenuStyleConfiguration.Label, Content == MenuStyleConfiguration.Content {
        self.init(content: { configuration.content }, label: { configuration.label })
        self.styleInUse = configuration.styleInUse
    }

    public init(
        _ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(content: content, label: { Text(titleKey) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(content: content, label: { Text(title) })
    }

    public init(
        _ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    ) where Label == Text {
        self.init(content: content, label: { Text(titleKey) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    ) where Label == Text {
        self.init(content: content, label: { Text(title) }, primaryAction: primaryAction)
    }

    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(content: content, label: { AtomicUI.Label(titleKey, systemImage: systemImage) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, @ViewBuilder content: () -> Content
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(content: content, label: { AtomicUI.Label(title, systemImage: systemImage) })
    }

    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(content: content, label: { AtomicUI.Label(titleKey, systemImage: systemImage) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(content: content, label: { AtomicUI.Label(title, systemImage: systemImage) }, primaryAction: primaryAction)
    }

    @Environment(\._formLayout) private var form

    public var body: some View {
        let presenter = self.presenter
        let source = self.source
        var configuration = MenuStyleConfiguration(label: AnyView(label), content: AnyView(content))
        let style: any MenuStyle = styleInUse == type(of: style) ? DefaultMenuStyle() : style
        configuration.styleInUse = type(of: style)
        let primaryAction = self.primaryAction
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
                if form == .grouped && style is DefaultMenuStyle && primaryAction == nil {
                    HStack(spacing: 0) {
                        styled.lineLimit(1)
                        Spacer(minLength: 8)
                        if indicator != .hidden { _MenuArrow(symbol: "chevron.down") }
                    }
                    .padding(.leading, 8)
                    .frame(maxWidth: .infinity, minHeight: 20, alignment: .leading)
                    .contentShape(Rectangle())
                } else if isBorderless && !isAutomaticToolbarMenu {
                    HStack(spacing: 0) {
                        styled
                            .font(.system(size: metrics.fontSize))
                        Spacer(minLength: 0)
                        if indicator != .hidden {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 9, weight: .bold))
                                .frame(width: 13, height: 10, alignment: .trailing)
                        }
                    }
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 5).fill(borderlessHighlight))
                } else if isBorderless {
                    // The arrow sits small and close to the label, as in SwiftUI's toolbars.
                    HStack(spacing: 3) {
                        styled
                        Spacer(minLength: 0)
                        if indicator != .hidden {
                            Image(systemName: "chevron.down")
                                .font(.system(size: 7.5, weight: .semibold))
                        }
                    }
                    .foregroundStyle(HierarchicalShapeStyle.secondary)
                    .padding(.leading, 2)
                    .padding(.trailing, indicator == .hidden ? 2 : 7)
                    .padding(.vertical, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 5).fill(borderlessHighlight))
                } else if primaryAction != nil {
                    // The label does the action and the arrow, apart from it, opens the menu.
                    HStack(spacing: 0) {
                        styled
                            .font(.system(size: metrics.fontSize))
                            .lineLimit(1)
                            .padding(.horizontal, metrics.titleInset)
                            .frame(maxWidth: .infinity)
                        if indicator != .hidden {
                            _SegmentLine()
                            Image(systemName: "chevron.down")
                                .font(.system(size: 8, weight: .bold))
                                .frame(width: 15)
                        }
                    }
                    .frame(height: metrics.height)
                    .background(alignment: .top) {
                        _NativeControlBezel(.plainBezel(size: controlSize.renderSize, isPressed: isPressed))
                            .frame(height: metrics.height)
                    }
                } else {
                    styled
                        .font(.system(size: metrics.fontSize))
                        .lineLimit(1)
                        .padding(.leading, metrics.titleInset)
                        .padding(.trailing, indicator == .hidden ? metrics.titleInset : metrics.chevronSpace)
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
            .overlay {
                // All but the arrow does the action.
                if let primaryAction {
                    Color.clear
                        .contentShape(Rectangle())
                        ._onPress(pressing: { isPressed = $0 }, perform: primaryAction)
                        .padding(.trailing, indicator == .hidden ? 0 : isBorderless ? metrics.chevronSpace : 16)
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
