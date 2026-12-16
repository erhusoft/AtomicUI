import AtomicCore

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

extension View {
    /// Presents a sheet when a binding to a Boolean value is true.
    public func sheet<Content: View>(
        isPresented: Binding<Bool>,
        onDismiss: (() -> Void)? = nil,
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        ZStack {
            self
            if isPresented.wrappedValue {
                content()
            } else {
                EmptyView()
            }
        }
    }

    /// Presents an alert when a binding to a Boolean value is true.
    public func alert(
        isPresented: Binding<Bool>,
        content: () -> Alert
    ) -> some View {
        ZStack {
            self
            if isPresented.wrappedValue {
                let alert = content()
                VStack(spacing: 8) {
                    alert.title
                    if let msg = alert.message {
                        msg
                    } else {
                        EmptyView()
                    }
                    Button(action: {
                        isPresented.wrappedValue = false
                        alert.primaryButton.action?()
                    }) {
                        alert.primaryButton.label
                    }
                }
            } else {
                EmptyView()
            }
        }
    }

    /// Presents a popover when a binding to a Boolean value is true.
    public func popover<Content: View>(
        isPresented: Binding<Bool>,
        attachmentAnchor: PopoverAttachmentAnchor = .rect(.zero),
        @ViewBuilder content: @escaping () -> Content
    ) -> some View {
        ZStack {
            self
            if isPresented.wrappedValue {
                content()
            } else {
                EmptyView()
            }
        }
    }

    /// Presents a confirmation dialog when a binding to a Boolean value is true.
    public func confirmationDialog<Actions: View>(
        _ title: Text,
        isPresented: Binding<Bool>,
        @ViewBuilder actions: () -> Actions
    ) -> some View {
        ZStack {
            self
            if isPresented.wrappedValue {
                VStack(spacing: 6) {
                    title
                    actions()
                }
            } else {
                EmptyView()
            }
        }
    }
}
