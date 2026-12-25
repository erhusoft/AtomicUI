#if os(macOS) || os(Windows)
@_spi(Host) import AtomicCore

/// The label of a button, a toggle or a menu in a window's toolbar, as AppKit's controls show theirs there.
struct _ToolbarControlLabel<Content: View>: _RemoveGlobalActorIsolation, View {
    enum Kind { case button, menu, splitMenu }

    var kind = Kind.button
    var isOn = false
    var isPressed = false
    @ViewBuilder let content: () -> Content
    @State private var isHovered = false
    @Environment(\.self) private var environment

    var body: some View {
        let size = environment.controlSize, metrics = _ToolbarMetrics(size), look = _ToolbarLook(environment)
        let padding = switch kind {
        case .button where environment._isInNavigationGroup: (metrics.padding + 2.5, metrics.padding + 2.5)
        case .button: (metrics.padding, metrics.padding)
        case .menu: (metrics.menuPadding, metrics.menuGap + metrics.menuArrow.width + metrics.menuEnd)
        case .splitMenu: (metrics.splitPadding, metrics.splitPadding + 1 + metrics.splitWidth)
        }
        content()
            .lineLimit(1)
            // Its symbols have the size of the control, whatever their font.
            .imageScale(size == .large ? .large : .medium)
            .environment(\._toolbarSymbolSize, size.pushButtonMetrics.fontSize)
            .foregroundStyle(look.color(look.labelInk(isOn: isOn, isPressed: isPressed)))
            .frame(minWidth: environment._isInNavigationGroup ? 19 : nil)
            .modifier(_ToolbarBezelLayout(
                leading: padding.0, trailing: padding.1, isOn: isOn, isPressed: isPressed, isHovered: isHovered,
                dimsAlways: kind != .button, arrow: kind == .button ? .none : kind == .menu ? .menu : .split))
            .contentShape(Rectangle())
            .onHover { isHovered = $0 }
    }
}
#endif
