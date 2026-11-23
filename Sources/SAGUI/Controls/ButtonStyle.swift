import SAGCore

/// Properties of a button being created (`SwiftUI.ButtonStyleConfiguration`).
public struct ButtonStyleConfiguration {
    /// A type-erased label for the button.
    public struct Label: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// Whether the button is currently pressed.
    public let isPressed: Bool

    /// A view representing the label of the button.
    public let label: Label

    public init(isPressed: Bool, label: Label) {
        self.isPressed = isPressed
        self.label = label
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all buttons within a view hierarchy (`SwiftUI.ButtonStyle`).
public protocol ButtonStyle {
    /// A view that represents the appearance of a button.
    associatedtype Body: View

    /// Creates a view that represents the body of a button.
    @ViewBuilder func makeBody(configuration: ButtonStyleConfiguration) -> Self.Body
}

/// The default button style.
public struct DefaultButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> ModifiedContent<ButtonStyleConfiguration.Label, _OpacityModifier> {
        configuration.label
            .opacity(configuration.isPressed ? 0.6 : 1.0)
    }
}

