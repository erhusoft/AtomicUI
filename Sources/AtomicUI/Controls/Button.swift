import AtomicCore

/// Internal protocol for triggering button actions from hosting containers.
public protocol _ButtonActionTrigger {
    var _buttonLabelText: String? { get }
    func _triggerAction()
}

/// A control that initiates an action (`SwiftUI.Button`).
public struct Button<Label: View>: View, _ButtonActionTrigger {
    public typealias Body = ModifiedContent<ModifiedContent<ButtonStyleConfiguration.Label, _PressModifier>, _OpacityModifier>

    private let action: () -> Void
    private let label: Label
    public let _buttonLabelText: String?
    private var role: ButtonRole?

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

    public var body: Body {
        // Built on pure AtomicCore primitives and gesture host triggers
        let config = ButtonStyleConfiguration(
            isPressed: false,
            label: ButtonStyleConfiguration.Label(label)
        )
        let defaultStyle = DefaultButtonStyle()
        let styled = defaultStyle.makeBody(configuration: config)
        // The press area goes inside the style's own modifier.
        return ModifiedContent(content: styled.content._onPress(isCancel: role == .cancel, perform: action), modifier: styled.modifier)
    }

    /// Invokes the button's action explicitly.
    public func performAction() {
        action()
    }

    public func _triggerAction() {
        action()
    }
}
