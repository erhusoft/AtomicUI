@_spi(Host) import AtomicCore
import AtomicRender

/// A control for presenting a menu of actions (`SwiftUI.Menu`).
public struct Menu<Label: View, Content: View>: _RemoveGlobalActorIsolation, View {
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

    @Environment(\._isInMenu) private var isInMenu

    public var body: some View {
        if isInMenu {
            _Submenu { content } label: { label }
        } else {
            button
        }
    }

    private static func styled<S: MenuStyle>(_ style: S, _ configuration: MenuStyleConfiguration) -> AnyView {
        AnyView(onMain({ $0.0.makeBody(configuration: $0.1) }, (style, configuration)))
    }

    private var button: some View {
        let presenter = self.presenter
        let source = self.source
        var configuration = MenuStyleConfiguration(label: AnyView(label._orStandIn()), content: AnyView(content))
        let style: any MenuStyle = styleInUse == type(of: style) ? DefaultMenuStyle() : style
        configuration.styleInUse = type(of: style)
        let primaryAction = self.primaryAction
        let styled = AnyView(Self.styled(style, configuration)._controlLabel())
        let isBorderless = style is BorderlessButtonMenuStyle
        let isAutomaticToolbarMenu = isInToolbar && !isBorderless
        let metrics = controlSize.popupMetrics
        let dark = colorScheme == .dark
        let borderlessHighlight = isPressed
            ? Color(white: dark ? 1 : 0, opacity: dark ? 0.16 : 0.10)
            : (isHovered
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
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .frame(height: metrics.height)
                    .contentShape(Rectangle())
                } else if isBorderless && primaryAction == nil {
                    HStack(spacing: 0) {
                        styled
                            .font(.system(size: metrics.fontSize))
                            .imageScale(isInToolbar && controlSize == .large ? .large : .medium)
                        Spacer(minLength: 0)
                        if indicator != .hidden {
                            _MenuChevron(tip: 2.75, start: controlSize == .mini ? -0.5 : -1.5)
                                .stroke(style: StrokeStyle(lineWidth: 1.5, lineCap: .round))
                                .frame(width: 13)
                                .frame(maxHeight: 10)
                                ._controlLabel()
                        }
                    }
                    .padding(.horizontal, 3)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .background(RoundedRectangle(cornerRadius: 5).fill(borderlessHighlight))
                } else if isAutomaticToolbarMenu {
                    _ToolbarControlLabel(kind: indicator == .hidden ? .button : primaryAction == nil ? .menu : .splitMenu,
                                         isPressed: isPressed) { styled }
                } else if primaryAction != nil {
                    // The label does the action and the arrow, apart from it, opens the menu: a group of two controls.
                    let group = controlSize.groupedButtonMetrics
                    HStack(spacing: 0) {
                        _GroupedLabel(isPressed: false) { styled.font(.system(size: metrics.fontSize)).lineLimit(1) }
                        if indicator != .hidden {
                            _SegmentLine(isDark: true, height: group.lineHeight).opacity(isBorderless ? 0 : 1)
                            _MenuChevron(tip: controlSize == .mini ? 2.75 : 2.5, start: controlSize == .mini ? -0.5 : -1)
                                .stroke(style: StrokeStyle(lineWidth: controlSize == .mini ? 1.5 : 1.375, lineCap: .round))
                                .frame(width: controlSize.splitArrowWidth, height: metrics.height)
                                ._controlLabel()
                        }
                    }
                    .modifier(_ControlInk(isBorderless ? ._ink(light: 0.5, dark: 0.55) : .primary))
                    .frame(height: metrics.height)
                    .background {
                        if !isBorderless {
                            _NativeControlBezel(.plainBezel(size: controlSize.renderSize, isPressed: isPressed))
                                .padding(.horizontal, group.bezelInset)
                                .offset(y: group.bezelOffset)
                                .environment(\.isEnabled, true)
                        }
                    }
                    .compositingGroup()
                } else {
                    styled
                        .font(.system(size: metrics.fontSize))
                        .lineLimit(1)
                        .padding(.leading, metrics.titleInset)
                        .padding(.trailing, indicator == .hidden ? metrics.titleInset : metrics.chevronSpace)
                        .padding(.bottom, controlSize == .mini ? 0 : 2)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .frame(height: metrics.height)
                        .background(
                            _NativeControlBezel(RenderControl(
                                .pullDownButton, size: controlSize.renderSize, isPressed: isPressed))
                                .offset(y: controlSize == .mini ? -1 : 0)
                        )
                        .compositingGroup()
                        ._controlBaseline(_ControlBaseline.menu[controlSize])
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
                        ._accessibilityLabel(from: label)
                        .padding(.trailing, indicator == .hidden ? 0
                            : isAutomaticToolbarMenu ? _ToolbarMetrics(controlSize).splitWidth + 1 : controlSize.splitArrowWidth + 1)
                }
            }
            // The buttons live here, unseen, once the menu is opened.
            _MenuContent(source: source) { content }
        }
    }
}

extension ControlSize {
    /// The room of the arrow of a menu that also does something by itself.
    var splitArrowWidth: Double {
        switch self {
        case .mini: 17
        case .small, .regular: 15
        case .large, .extraLarge: 25
        }
    }
}

/// Keeps the items of a context menu with their view.
private struct _ContextMenu<Items: View>: _RemoveGlobalActorIsolation, ViewModifier {
    @State private var source = _MenuSource()
    let items: Items

    func body(content: Content) -> some View {
        content
            .background(_MenuContent(source: source) { items })
            ._contextMenu(source)
    }
}

nonisolated extension View {
    /// Opens a menu of actions on a secondary click on this view.
    public func contextMenu<MenuItems: View>(@ViewBuilder menuItems: () -> MenuItems) -> some View {
        modifier(_ContextMenu(items: menuItems()))
    }
}
