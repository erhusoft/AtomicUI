import AtomicCore

/// A representation of an alert presentation (`SwiftUI.Alert`).
public struct Alert: Sendable {
    /// A button displayed in an alert (`SwiftUI.Alert.Button`).
    public struct Button: Sendable {
        public enum Style: Sendable {
            case `default`
            case cancel
            case destructive
        }

        public let style: Style
        public let label: Text
        public let action: (@Sendable () -> Void)?

        public init(style: Style, label: Text, action: (@Sendable () -> Void)? = nil) {
            self.style = style
            self.label = label
            self.action = action
        }

        public static func `default`(_ label: Text, action: (@Sendable () -> Void)? = nil) -> Button {
            Button(style: .default, label: label, action: action)
        }

        public static func cancel(_ label: Text = Text("Cancel"), action: (@Sendable () -> Void)? = nil) -> Button {
            Button(style: .cancel, label: label, action: action)
        }

        public static func destructive(_ label: Text, action: (@Sendable () -> Void)? = nil) -> Button {
            Button(style: .destructive, label: label, action: action)
        }
    }

    public let title: Text
    public let message: Text?
    public let primaryButton: Button
    public let secondaryButton: Button?

    public init(
        title: Text,
        message: Text? = nil,
        dismissButton: Button? = nil
    ) {
        self.title = title
        self.message = message
        self.primaryButton = dismissButton ?? .cancel()
        self.secondaryButton = nil
    }

    public init(
        title: Text,
        message: Text? = nil,
        primaryButton: Button,
        secondaryButton: Button
    ) {
        self.title = title
        self.message = message
        self.primaryButton = primaryButton
        self.secondaryButton = secondaryButton
    }
}
