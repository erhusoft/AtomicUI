import AtomicCore

/// Internal protocol for triggering button actions from hosting containers.
public protocol _ButtonActionTrigger {
    var _buttonLabelText: String? { get }
    func _triggerAction()
}

/// A control that initiates an action (`SwiftUI.Button`).
public struct Button<Label: View>: View, _ButtonActionTrigger {
    private let action: () -> Void
    private let label: Label
    public let _buttonLabelText: String?
    private var role: ButtonRole?
    @Environment(\.buttonStyle) private var style
    @Environment(\.primitiveButtonStyle) private var primitiveStyle
    @State private var isPressed = false

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
        self._buttonLabelText = nil
    }

    public init(_ titleKey: String, action: @escaping () -> Void) where Label == Text {
        self.action = action
        self.label = Text(titleKey)
        self._buttonLabelText = titleKey
    }

    public init(_ titleKey: String, role: ButtonRole?, action: @escaping () -> Void) where Label == Text {
        self.role = role
        self.action = action
        self.label = Text(titleKey)
        self._buttonLabelText = titleKey
    }

    public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.role = role
        self.action = action
        self.label = label()
        self._buttonLabelText = nil
    }

    public var body: some View {
        // A primitive style draws the button and handles the interaction itself.
        if let primitiveStyle {
            return AnyView(Self.styled(primitiveStyle, PrimitiveButtonStyleConfiguration(
                label: AnyView(label), role: role, trigger: action)))
        }
        let config = ButtonStyleConfiguration(
            isPressed: isPressed,
            label: ButtonStyleConfiguration.Label(label),
            role: role
        )
        // The press area takes all that the style draws.
        return AnyView(Self.styled(style, config)
            ._onPress(isCancel: role == .cancel, pressing: { isPressed = $0 }, perform: action))
    }

    private static func styled<S: PrimitiveButtonStyle>(_ style: S, _ configuration: PrimitiveButtonStyleConfiguration) -> AnyView {
        AnyView(style.makeBody(configuration: configuration))
    }

    private static func styled<S: ButtonStyle>(_ style: S, _ configuration: ButtonStyleConfiguration) -> AnyView {
        AnyView(style.makeBody(configuration: configuration))
    }

    /// Creates a button with a title and a system symbol.
    public init(_ titleKey: String, systemImage: String, action: @escaping () -> Void) where Label == AtomicUI.Label<Text, Image> {
        self.init(titleKey, systemImage: systemImage, role: nil, action: action)
    }

    public init(_ titleKey: String, systemImage: String, role: ButtonRole?, action: @escaping () -> Void)
    where Label == AtomicUI.Label<Text, Image> {
        self.role = role
        self.action = action
        self.label = AtomicUI.Label(titleKey, systemImage: systemImage)
        self._buttonLabelText = titleKey
    }

    /// Invokes the button's action explicitly.
    public func performAction() {
        action()
    }

    public func _triggerAction() {
        action()
    }
}
