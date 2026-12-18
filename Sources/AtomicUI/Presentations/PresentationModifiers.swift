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

/// What a presentation looks like over the window: the window dimmed, and a card in the middle.
private struct PresentationChrome<Content: View>: View {
    let width: Double?
    let dismissesOutside: Bool
    /// Whether Escape closes it without pressing any of its buttons.
    let dismissesOnEscape: Bool
    let dismiss: () -> Void
    let content: Content

    var body: some View {
        ZStack {
            Color(white: 0, opacity: 0.25)
                ._barrier(cancel: dismissesOnEscape ? dismiss : nil) {
                    if dismissesOutside { dismiss() }
                }
            content
                .padding(16)
                .frame(width: width)
                .background(_WithControlPalette { RoundedRectangle(cornerRadius: 10).fill($0.card) })
                // A click on the card itself goes nowhere.
                ._onPress {}
                .padding(16)
        }
    }
}

extension View {
    /// Shows `content` over the window while `isPresented` is true.
    private func presentation<Content: View>(
        isPresented: Binding<Bool>,
        width: Double? = nil,
        dismissesOutside: Bool = false,
        dismissesOnEscape: Bool = true,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        // The binding is only used on the main thread, where presentations are dismissed.
        nonisolated(unsafe) let presented = isPresented
        return overlay {
            if isPresented.wrappedValue {
                PresentationChrome(
                    width: width,
                    dismissesOutside: dismissesOutside,
                    dismissesOnEscape: dismissesOnEscape,
                    dismiss: { isPresented.wrappedValue = false },
                    content: content()
                        .environment(\.dismiss, DismissAction { presented.wrappedValue = false })
                )
                .onDisappear { onDismiss?() }
                ._windowOverlay()
            }
        }
    }

    /// Presents a sheet when a binding to a Boolean value is true.
    public func sheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        presentation(isPresented: isPresented, onDismiss: onDismiss, content: content)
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
        return presentation(isPresented: isPresented, onDismiss: onDismiss) {
            if let value = item.wrappedValue {
                content(value)
            }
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
                alert.title.font(.system(size: 13, weight: .bold))
                if let message = alert.message {
                    message
                }
                HStack(spacing: 8) {
                    ForEach(Array(buttons.indices), id: \.self) { index in
                        let cancels = buttons.count == 1 || buttons[index].style == .cancel
                        Button(role: cancels ? .cancel : nil, action: {
                            isPresented.wrappedValue = false
                            buttons[index].action?()
                        }) {
                            _WithControlPalette { palette in
                                buttons[index].label
                                    .foregroundColor(buttons[index].style == .destructive
                                        ? palette.destructive : palette.accent)
                            }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 4)
                                .background(_WithControlPalette { RoundedRectangle(cornerRadius: 5).fill($0.subtle) })
                        }
                        .buttonStyle(.plain)
                        .keyboardShortcut(index == accepting ? .defaultAction : nil)
                    }
                }
            }
        }
    }

    /// The title, message and buttons of an alert or a dialog. Any button closes it.
    private func choices<Actions: View, Message: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        dismissesOutside: Bool,
        actions: Actions,
        message: Message
    ) -> some View {
        // A dialog can be left without choosing; an alert asks for one of its buttons.
        presentation(isPresented: isPresented, width: 260, dismissesOutside: dismissesOutside,
                     dismissesOnEscape: dismissesOutside) {
            VStack(spacing: 10) {
                title.font(.system(size: 13, weight: .bold))
                message
                VStack(spacing: 8) {
                    if Actions.self == EmptyView.self {
                        Button("OK", role: .cancel) {}
                            .keyboardShortcut(.defaultAction)
                    } else {
                        actions
                    }
                }
                ._accentForeground()
                .buttonStyle(_DialogButtonStyle())
                ._afterPress { isPresented.wrappedValue = false }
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
        choices(Text(titleKey), isPresented: isPresented, dismissesOutside: false,
                actions: actions(), message: message())
    }

    /// Presents an alert with buttons.
    public func alert<Actions: View>(
        _ titleKey: String,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        choices(Text(titleKey), isPresented: isPresented, dismissesOutside: false,
                actions: actions(), message: EmptyView())
    }

    /// Presents a transient panel attached to this view while the binding is true.
    public func popover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.zero),
        arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        modifier(AttachedPopover(isPresented: isPresented, anchor: attachmentAnchor, edge: arrowEdge, panel: content))
    }

    /// Presents an attached panel for the current item.
    public func popover<Item: Identifiable, Content: View>(
        item: Binding<Item?>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.zero),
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
        choices(title, isPresented: isPresented, dismissesOutside: true, actions: actions(), message: EmptyView())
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

private struct AttachedPopover<Panel: View>: ViewModifier {
    let isPresented: Binding<Bool>
    let anchor: PopoverAttachmentAnchor
    let edge: Edge?
    let panel: () -> Panel

    func body(content: Content) -> some View {
        nonisolated(unsafe) let presented = isPresented
        let dismiss = { isPresented.wrappedValue = false }
        let popup = isPresented.wrappedValue ? panel()
            .environment(\.dismiss, DismissAction { presented.wrappedValue = false })
            .padding(12)
            .background(_WithControlPalette { RoundedRectangle(cornerRadius: 10).fill($0.card) })
            ._onPress {} : nil
        return content._anchoredWindowOverlay(panel: popup,
            backdrop: Color.clear._barrier(cancel: dismiss, perform: dismiss),
            position: { frame, size, area in anchor.origin(in: frame, panel: size, window: area, edge: edge) })
    }
}

private extension PopoverAttachmentAnchor {
    func origin(in frame: LayoutRect, panel: LayoutSize, window: LayoutSize, edge: Edge?) -> LayoutPoint {
        let anchor: LayoutRect
        switch self {
        case .rect(let rect):
            anchor = rect == .zero ? frame : LayoutRect(
                x: frame.origin.x + rect.origin.x, y: frame.origin.y + rect.origin.y,
                width: rect.width, height: rect.height)
        case .point(let point):
            anchor = LayoutRect(x: frame.origin.x + frame.width * point.x,
                                y: frame.origin.y + frame.height * point.y, width: 0, height: 0)
        }
        let gap = 5.0
        let side = edge ?? (anchor.origin.y + anchor.height + gap + panel.height <= window.height ? .top : .bottom)
        var x = anchor.origin.x + (anchor.width - panel.width) / 2
        var y = anchor.origin.y + (anchor.height - panel.height) / 2
        switch side {
        case .top: y = anchor.origin.y + anchor.height + gap
        case .bottom: y = anchor.origin.y - panel.height - gap
        case .leading: x = anchor.origin.x + anchor.width + gap
        case .trailing: x = anchor.origin.x - panel.width - gap
        }
        return LayoutPoint(x: max(0, min(x, window.width - panel.width)),
                           y: max(0, min(y, window.height - panel.height)))
    }
}
