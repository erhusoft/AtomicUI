import Foundation
@_spi(Host) import AtomicCore

/// A view modifier that manages presentation state (`SwiftUI.PresentationMode`).
public struct PresentationMode: Sendable {
    public var isPresented: Bool

    public init(isPresented: Bool = false) {
        self.isPresented = isPresented
    }

    public mutating func dismiss() {
        isPresented = false
    }
}

/// What a presentation looks like over the window: the window dimmed, and a macOS modal card in the middle.
private struct PresentationChrome<Content: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.colorScheme) private var colorScheme
    let width: CGFloat?
    let dismissesOutside: Bool
    /// Whether Escape closes it without pressing any of its buttons.
    let dismissesOnEscape: Bool
    let dismiss: () -> Void
    let content: Content
    @State private var settings = PresentationSettings()

    /// Closes it as the user asks without its controls: after confirming it, or not at all.
    private func leave() {
        if let confirm = settings.confirm { confirm() } else if !settings.isDismissDisabled { dismiss() }
    }

    var body: some View {
        let isDark = colorScheme == .dark
        let surface = Color(white: isDark ? 0.16 : 0.945)
        let border = Color(white: isDark ? 1 : 0, opacity: isDark ? 0.16 : 0.14)
        let shadow = Color(white: 0, opacity: isDark ? 0.55 : 0.28)
        let radius = settings.cornerRadius ?? 10
        return ZStack {
            Color(white: 0, opacity: isDark ? 0.38 : 0.20)
                ._barrier(cancel: dismissesOnEscape ? leave : nil) {
                    if dismissesOutside { leave() }
                }
            // An alert has its own width and room around it; a sheet is all of its content.
            _SheetLayout(sizing: settings.sizing ?? AutomaticPresentationSizing(), isSheet: width == nil) {
                content
                    .onPreferenceChange(PresentationSettingsKey.self) { settings = $0 }
                    .modifier(_SheetToolbar(isSheet: width == nil))
                    .padding(width == nil ? 0 : 16)
            }
                .frame(width: width)
                .background { settings.background.map { $0.clipShape(RoundedRectangle(cornerRadius: radius)) } }
                .background(
                    RoundedRectangle(cornerRadius: radius)
                        .fill(surface)
                        .shadow(color: shadow, radius: 18, x: 0, y: 8)
                )
                .overlay(
                    RoundedRectangle(cornerRadius: radius)
                        .stroke(border, lineWidth: 1)
                )
                // A click on the card itself goes nowhere.
                ._onPress(isButton: false) {}
                .padding(16)
        }
    }
}

/// A sheet: a window over the one of the view, or a card drawn over the views where there is none.
private struct _Sheet<Content: View>: _RemoveGlobalActorIsolation, View {
    let isPresented: Binding<Bool>
    let onDismiss: (() -> Void)?
    let content: () -> Content
    #if os(macOS) || os(Windows)
    @Environment(\._systemPopoverHost) private var host
    /// What was chosen when it was presented.
    @State private var isWindow = Choice()

    private final class Choice { var value: Bool? }

    private var usesWindow: Bool {
        if let value = isWindow.value { return value }
        let host = host
        let value = MainActor.assumeIsolated { _presentsWindows(host) }
        isWindow.value = value
        return value
    }
    #endif

    var body: some View {
        #if os(macOS) || os(Windows)
        if usesWindow {
            _SystemSheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
        } else {
            drawn
        }
        #else
        drawn
        #endif
    }

    private var drawn: some View {
        Color.clear.allowsHitTesting(false).presentation(isPresented: isPresented, onDismiss: onDismiss, content: content)
    }
}

/// Reads `isPresented` in its own body so attaching `.presentation` / `.alert` does not subscribe the caller's body
/// to `isPresented` writes [O: AtomicUI/Probes, `restaurant`].
private struct _OverlayPresentation<Content: View>: _RemoveGlobalActorIsolation, View {
    let isPresented: Binding<Bool>
    let width: CGFloat?
    let dismissesOutside: Bool
    let dismissesOnEscape: Bool
    let onDismiss: (() -> Void)?
    let content: () -> Content
    #if os(macOS) || os(Windows)
    @Environment(\._systemPopoverHost) private var host
    #endif

    var body: some View {
        nonisolated(unsafe) let presented = isPresented
        if isPresented.wrappedValue {
            #if os(macOS) || os(Windows)
            if let width, MainActor.assumeIsolated({ _presentsWindows(host) }) {
                // On macOS, both alerts and confirmation dialogs present as centered window-modal alerts that
                // block outside clicks, native controls, and the window toolbar.
                _SystemSheet(isPresented: isPresented, isAlert: true, onDismiss: onDismiss) {
                    content()
                        .padding(.top, 20)
                        .padding(.horizontal, 16)
                        .padding(.bottom, 16)
                        .frame(width: width)
                }
            } else {
                overlay(presented)
            }
            #else
            overlay(presented)
            #endif
        }
    }

    private func overlay(_ presented: Binding<Bool>) -> some View {
            nonisolated(unsafe) let presented = presented
            return PresentationChrome(
                width: width,
                dismissesOutside: dismissesOutside,
                dismissesOnEscape: dismissesOnEscape,
                dismiss: { isPresented.wrappedValue = false },
                content: content()
                    .environment(\._isSceneRoot, false)
                    .environment(\._usesWindowToolbar, false)
                    .environment(\._isInSheet, width == nil)
                    .environment(\._isPresented, true)
                    .environment(\.dismiss, DismissAction { presented.wrappedValue = false })
            )
            .onDisappear { onDismiss?() }
            ._windowOverlay()
    }
}

/// Reads `isPresented` in its own body so attaching `.sheet(isPresented:)` does not subscribe the caller's body
/// to `isPresented` writes, matching SwiftUI macOS 15.8.3 [O: AtomicUI/Probes, `restaurant`].
private struct _SheetItemContent<Item: Identifiable, Content: View>: _RemoveGlobalActorIsolation, View {
    let item: Binding<Item?>
    let content: (Item) -> Content
    @State private var retained = Box()

    private final class Box {
        var value: Item?
    }

    var body: some View {
        let current = item.wrappedValue ?? retained.value
        let _ = { if let value = item.wrappedValue { retained.value = value } }()
        if let current {
            content(current).id(current.id)
        }
    }
}

private struct _SheetPresentation<Content: View>: _RemoveGlobalActorIsolation, View {
    let isPresented: Binding<Bool>
    let onDismiss: (() -> Void)?
    let content: () -> Content

    var body: some View {
        if isPresented.wrappedValue {
            _Sheet(isPresented: isPresented, onDismiss: onDismiss, content: content)
        }
    }
}

/// Checks whether an alert/dialog actions view tree contains a destructive `ButtonRole`.
private func _containsDestructiveRole(_ value: Any, depth: Int = 0) -> Bool {
    guard depth < 6 else { return false }
    if let role = value as? ButtonRole { return role == .destructive }
    for child in Mirror(reflecting: value).children {
        if let role = child.value as? ButtonRole, role == .destructive { return true }
        if _containsDestructiveRole(child.value, depth: depth + 1) { return true }
    }
    return false
}

nonisolated extension View {
    /// Shows `content` over the window while `isPresented` is true.
    fileprivate func presentation<Content: View>(
        isPresented: Binding<Bool>,
        width: CGFloat? = nil,
        dismissesOutside: Bool = false,
        dismissesOnEscape: Bool = true,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        overlay {
            _OverlayPresentation(
                isPresented: isPresented,
                width: width,
                dismissesOutside: dismissesOutside,
                dismissesOnEscape: dismissesOnEscape,
                onDismiss: onDismiss,
                content: content
            )
        }
    }

    /// Presents a sheet when a binding to a Boolean value is true.
    public func sheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        overlay {
            _SheetPresentation(isPresented: isPresented, onDismiss: onDismiss, content: content)
        }
    }

    /// Presents a sheet for the item of a binding, while there is one.
    public func sheet<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        let isPresented = Binding<Bool>(
            get: { item.wrappedValue != nil },
            set: { if !$0 { item.wrappedValue = nil } })
        return sheet(isPresented: isPresented, onDismiss: onDismiss) {
            _SheetItemContent(item: item, content: content)
        }
    }

    /// Presents an alert when a binding to a Boolean value is true.
    public func alert(
        isPresented: Binding<Bool>,
        content: () -> Alert
    ) -> some View {
        let alert = content()
        // A button that cancels comes first.
        let buttons = [alert.primaryButton, alert.secondaryButton].compactMap { $0 }
            .enumerated()
            .sorted { ($0.element.style != .cancel ? 1 : 0, $0.offset) < ($1.element.style != .cancel ? 1 : 0, $1.offset) }
            .map(\.element)
        // Return takes the choice that neither cancels nor destroys, or the only one there is.
        let accepting = buttons.count == 1 ? 0 : buttons.firstIndex { $0.style == .default }
        return presentation(isPresented: isPresented, width: 260, dismissesOnEscape: false) {
            VStack(spacing: 10) {
                _DialogIcon()
                    .padding(.bottom, 4)
                alert.title
                    .font(.system(size: 13, weight: .bold))
                    .multilineTextAlignment(.center)
                if let message = alert.message {
                    message
                        .font(.system(size: 11))
                        .multilineTextAlignment(.center)
                }
                HStack(spacing: 8) {
                    ForEach(Array(buttons.indices), id: \.self) { index in
                        let cancels = buttons.count == 1 || buttons[index].style == .cancel
                        let isDestructive = buttons[index].style == .destructive
                        let isDefault = index == accepting && buttons[index].style == .default
                        Button(role: cancels ? .cancel : nil, action: {
                            isPresented.wrappedValue = false
                            buttons[index].action?()
                        }) {
                            _WithControlPalette { palette in
                                buttons[index].label
                                    .font(.system(size: 13, weight: isDefault || isDestructive ? .medium : .regular))
                                    .foregroundColor(
                                        isDefault ? .white :
                                            (isDestructive ? palette.destructive : .primary)
                                    )
                                    .frame(maxWidth: .infinity)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 6)
                                    .background(
                                        RoundedRectangle(cornerRadius: 6)
                                            .fill(isDefault ? palette.accent : palette.subtle)
                                    )
                            }
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(index == accepting ? .defaultAction : nil)
                    }
                }
                .padding(.top, 6)
            }
        }
    }

    /// The title, message and buttons of an alert or a dialog. Any button closes it.
    func _choices<Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        dismissesOutside: Bool,
        actions: Actions,
        message: Message
    ) -> some View {
        let hasDestructive = _containsDestructiveRole(actions)
        // A dialog can be left without choosing; an alert asks for one of its buttons.
        return presentation(isPresented: isPresented, width: 260, dismissesOutside: dismissesOutside,
                     dismissesOnEscape: dismissesOutside) {
            VStack(spacing: 10) {
                _DialogIcon()
                    .padding(.bottom, 4)
                title
                    .font(.system(size: 13, weight: .bold))
                    .multilineTextAlignment(.center)
                message
                    .font(.system(size: 11))
                    .multilineTextAlignment(.center)
                Group {
                    if Actions.self == EmptyView.self {
                        Button("OK", role: .cancel) {}
                            .keyboardShortcut(.defaultAction)
                            .environment(\._dialogButtonContext, _DialogButtonContext(isFirst: true))
                    } else {
                        Group(subviews: actions) { subviews in
                            if subviews.count <= 2 {
                                HStack(spacing: 8) {
                                    ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                                        subview.environment(
                                            \._dialogButtonContext,
                                            _DialogButtonContext(isFirst: index == 0, isStacked: false, hasDestructive: hasDestructive)
                                        )
                                    }
                                }
                            } else {
                                VStack(spacing: 6) {
                                    ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                                        subview.environment(
                                            \._dialogButtonContext,
                                            _DialogButtonContext(isFirst: index == 0, isStacked: true, hasDestructive: hasDestructive)
                                        )
                                    }
                                }
                            }
                        }
                    }
                }
                .padding(.top, 6)
                .buttonStyle(_DialogButtonStyle())
                ._afterPress { isPresented.wrappedValue = false }
                _DialogSuppression()
            }
        }
    }

    /// Presents an alert with buttons and a message.
    public func alert<Actions: View, Message: View>(
        _ titleKey: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) -> some View {
        _choices(Text(titleKey), isPresented: isPresented, dismissesOutside: false,
                actions: actions(), message: message())
    }

    /// Presents an alert with buttons.
    public func alert<Actions: View>(
        _ titleKey: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        _choices(Text(titleKey), isPresented: isPresented, dismissesOutside: false,
                actions: actions(), message: EmptyView())
    }

    /// Presents a transient panel attached to this view while the binding is true.
    public func popover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(AttachedPopover(isPresented: isPresented, anchor: attachmentAnchor, edge: arrowEdge, panel: content))
    }

    /// Presents a panel drawn over the window, attached to this view: for the panels of controls that share their
    /// state and environment with the view, where the system popover would host them apart.
    func _anchoredPopover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(AttachedPopover(isPresented: isPresented, anchor: attachmentAnchor, edge: arrowEdge, panel: content, drawn: true))
    }

    /// Presents an attached panel for the current item.
    public func popover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping (Item) -> Content
    ) -> some View {
        popover(isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } }),
                attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge) {
            if let value = item.wrappedValue {
                content(value)
            }
        }
    }

    /// Presents a confirmation dialog when a binding to a Boolean value is true.
    public func confirmationDialog<Actions: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        _choices(title, isPresented: isPresented, dismissesOutside: true, actions: actions(), message: EmptyView())
    }

    /// Presents a confirmation dialog with a plain title.
    public func confirmationDialog<Actions: View>(
        _ titleKey: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        confirmationDialog(Text(titleKey), isPresented: isPresented, actions: actions)
    }
}

private struct AttachedPopover<Panel: View>: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce {
    @Environment(\.colorScheme) private var colorScheme
    let isPresented: Binding<Bool>
    let anchor: PopoverAttachmentAnchor
    let edge: Edge?
    let panel: () -> Panel
    var drawn = false

    @ViewBuilder func body(content: Content) -> some View {
        let isDark = colorScheme == .dark
        #if os(macOS) || os(Windows)
        if !drawn {
            // The system popover: attached with its arrow, past the window's edges, closed by a press anywhere else.
            content.modifier(_SystemPopover(isPresented: isPresented, panel: panel, anchor: anchor, edge: edge, isDark: isDark))
        } else {
            drawnPanel(isDark, content: content)
        }
        #else
        drawnPanel(isDark, content: content)
        #endif
    }

    /// The panel drawn over the window, under a barrier that dismisses it when pressed.
    private func drawnPanel(_ isDark: Bool, content: Content) -> some View {
        nonisolated(unsafe) let presented = isPresented
        let dismiss = { isPresented.wrappedValue = false }
        let popup = isPresented.wrappedValue ? panel()
            .environment(\._isSceneRoot, false)
            .environment(\._usesWindowToolbar, false)
            .environment(\.dismiss, DismissAction { presented.wrappedValue = false })
            .padding(12)
            ._onPress(isButton: false) {} : nil
        return content._anchoredWindowOverlay(
            panel: popup,
            backdrop: Color.clear._barrier(cancel: dismiss, perform: dismiss),
            position: { frame, size, area in
                anchor.placement(in: frame, panel: size, window: area, edge: edge).origin
            },
            chrome: { frame, panelRect, area in
                let placement = anchor.placement(in: frame, panel: panelRect.size, window: area, edge: edge)
                return popoverChromeItems(for: panelRect, side: placement.side, arrowCenter: placement.arrowCenter, isDark: isDark)
            }
        )
    }
}

private enum PopoverMetrics {
    static let cornerRadius = 10.0
    static let arrowWidth = 22.0
    static let arrowHeight = 11.0
    static let tipGap = 2.0
}

private struct PopoverPlacement {
    let origin: LayoutPoint
    let side: Edge
    let arrowCenter: Double
}

private extension PopoverAttachmentAnchor {
    func placement(in frame: LayoutRect, panel: LayoutSize, window: LayoutSize, edge: Edge?) -> PopoverPlacement {
        let anchor: LayoutRect
        switch self {
        case .rect(let rect):
            anchor = rect._part(of: frame)
        case .point(let point):
            anchor = LayoutRect(x: frame.origin.x + frame.width * point.x,
                                y: frame.origin.y + frame.height * point.y, width: 0, height: 0)
        }
        let arrowHeight = PopoverMetrics.arrowHeight
        let totalOffset = arrowHeight + PopoverMetrics.tipGap
        // The side of the panel where its arrow is. The edge of the popover names the border of the anchor that the
        // arrow points to, as `SwiftUI.Popover.arrowEdge`, so the arrow sits on the other side of the panel, and
        // without one the panel opens over the anchor, as the system does.
        let side: Edge
        if let edge {
            switch edge {
            case .top: side = .bottom
            case .bottom: side = .top
            case .leading: side = .trailing
            case .trailing: side = .leading
            }
        } else if anchor.origin.y - totalOffset - panel.height >= 0 {
            side = .bottom
        } else if anchor.origin.y + anchor.height + totalOffset + panel.height <= window.height {
            side = .top
        } else if anchor.origin.x - totalOffset - panel.width >= 0 {
            side = .trailing
        } else if anchor.origin.x + anchor.width + totalOffset + panel.width <= window.width {
            side = .leading
        } else {
            side = (window.height - (anchor.origin.y + anchor.height)) >= anchor.origin.y ? .bottom : .top
        }

        let anchorMidX = anchor.origin.x + anchor.width / 2
        let anchorMidY = anchor.origin.y + anchor.height / 2
        var x = anchorMidX - panel.width / 2
        var y = anchorMidY - panel.height / 2
        switch side {
        case .top: y = anchor.origin.y + anchor.height + totalOffset
        case .bottom: y = anchor.origin.y - panel.height - totalOffset
        case .leading: x = anchor.origin.x + anchor.width + totalOffset
        case .trailing: x = anchor.origin.x - panel.width - totalOffset
        }

        let minX = side == .leading ? arrowHeight : 0
        let maxX = max(minX, window.width - panel.width - (side == .trailing ? arrowHeight : 0))
        let minY = side == .top ? arrowHeight : 0
        let maxY = max(minY, window.height - panel.height - (side == .bottom ? arrowHeight : 0))
        let origin = LayoutPoint(x: min(max(x, minX), maxX), y: min(max(y, minY), maxY))

        let r = min(PopoverMetrics.cornerRadius, min(panel.width, panel.height) / 2)
        let arrowCenter: Double
        switch side {
        case .top, .bottom:
            let hw = min(PopoverMetrics.arrowWidth / 2, max(4, panel.width / 2 - r))
            let minPos = origin.x + r + hw
            let maxPos = max(minPos, origin.x + panel.width - r - hw)
            arrowCenter = min(max(anchorMidX, minPos), maxPos)
        case .leading, .trailing:
            let hw = min(PopoverMetrics.arrowWidth / 2, max(4, panel.height / 2 - r))
            let minPos = origin.y + r + hw
            let maxPos = max(minPos, origin.y + panel.height - r - hw)
            arrowCenter = min(max(anchorMidY, minPos), maxPos)
        }
        return PopoverPlacement(origin: origin, side: side, arrowCenter: arrowCenter)
    }
}

private func popoverCalloutPath(rect: LayoutRect, side: Edge, arrowCenter: Double) -> Path {
    let x0 = rect.origin.x
    let y0 = rect.origin.y
    let x1 = rect.origin.x + rect.width
    let y1 = rect.origin.y + rect.height
    let r = min(PopoverMetrics.cornerRadius, min(rect.width, rect.height) / 2)
    let arrowH = PopoverMetrics.arrowHeight
    let isHorizontalEdge = (side == .top || side == .bottom)
    let hw = min(PopoverMetrics.arrowWidth / 2, max(4, (isHorizontalEdge ? rect.width : rect.height) / 2 - r))

    var path = Path()
    path.move(to: LayoutPoint(x: x0 + r, y: y0))

    // Top edge
    if side == .top {
        path.addLine(to: LayoutPoint(x: arrowCenter - hw, y: y0))
        path.addLine(to: LayoutPoint(x: arrowCenter, y: y0 - arrowH))
        path.addLine(to: LayoutPoint(x: arrowCenter + hw, y: y0))
    }
    path.addLine(to: LayoutPoint(x: x1 - r, y: y0))
    path.addQuadCurve(to: LayoutPoint(x: x1, y: y0 + r), control: LayoutPoint(x: x1, y: y0))

    // Right edge
    if side == .trailing {
        path.addLine(to: LayoutPoint(x: x1, y: arrowCenter - hw))
        path.addLine(to: LayoutPoint(x: x1 + arrowH, y: arrowCenter))
        path.addLine(to: LayoutPoint(x: x1, y: arrowCenter + hw))
    }
    path.addLine(to: LayoutPoint(x: x1, y: y1 - r))
    path.addQuadCurve(to: LayoutPoint(x: x1 - r, y: y1), control: LayoutPoint(x: x1, y: y1))

    // Bottom edge
    if side == .bottom {
        path.addLine(to: LayoutPoint(x: arrowCenter + hw, y: y1))
        path.addLine(to: LayoutPoint(x: arrowCenter, y: y1 + arrowH))
        path.addLine(to: LayoutPoint(x: arrowCenter - hw, y: y1))
    }
    path.addLine(to: LayoutPoint(x: x0 + r, y: y1))
    path.addQuadCurve(to: LayoutPoint(x: x0, y: y1 - r), control: LayoutPoint(x: x0, y: y1))

    // Left edge
    if side == .leading {
        path.addLine(to: LayoutPoint(x: x0, y: arrowCenter + hw))
        path.addLine(to: LayoutPoint(x: x0 - arrowH, y: arrowCenter))
        path.addLine(to: LayoutPoint(x: x0, y: arrowCenter - hw))
    }
    path.addLine(to: LayoutPoint(x: x0, y: y0 + r))
    path.addQuadCurve(to: LayoutPoint(x: x0 + r, y: y0), control: LayoutPoint(x: x0, y: y0))
    path.closeSubpath()
    return path
}

private func popoverChromeItems(for panelRect: LayoutRect, side: Edge, arrowCenter: Double, isDark: Bool) -> [DisplayListItem] {
    let callout = popoverCalloutPath(rect: panelRect, side: side, arrowCenter: arrowCenter)
    let bounds = callout.boundingRect
    let fillWhite = isDark ? 0.18 : 0.965
    let strokeWhite = isDark ? 1.0 : 0.0
    let strokeAlpha = isDark ? 0.18 : 0.14
    let shadowAlpha = isDark ? 0.50 : 0.22
    let shadowRadius = isDark ? 16.0 : 14.0
    let version = DisplayVersion(value: 1)

    return [
        DisplayListItem(
            frame: bounds.origin, size: bounds.size, version: version, identity: 0x504F_5001, payload: 0,
            content: .beginShadow(radius: shadowRadius, x: 0, y: 6, red: 0, green: 0, blue: 0, alpha: shadowAlpha)
        ),
        DisplayListItem(
            frame: bounds.origin, size: bounds.size, version: version, identity: 0x504F_5002, payload: 0,
            content: .path(
                description: "popover-callout",
                colorRed: fillWhite, colorGreen: fillWhite, colorBlue: fillWhite, colorAlpha: 1.0,
                isStroke: false, lineWidth: 0, elements: callout.elements
            )
        ),
        DisplayListItem(
            frame: bounds.origin, size: bounds.size, version: version, identity: 0x504F_5003, payload: 0,
            content: .endEffect
        ),
        DisplayListItem(
            frame: bounds.origin, size: bounds.size, version: version, identity: 0x504F_5004, payload: 0,
            content: .path(
                description: "popover-border",
                colorRed: strokeWhite, colorGreen: strokeWhite, colorBlue: strokeWhite, colorAlpha: strokeAlpha,
                isStroke: true, lineWidth: 1.0, elements: callout.elements
            )
        ),
    ]
}
