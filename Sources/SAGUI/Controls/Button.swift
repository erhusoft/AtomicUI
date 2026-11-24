import SAGCore

/// Internal protocol for triggering button actions from hosting containers.
public protocol _ButtonActionTrigger {
    var _buttonLabelText: String? { get }
    func _triggerAction()
}

/// A control that initiates an action (`SwiftUI.Button`).
public struct Button<Label: View>: View, _ButtonActionTrigger {
    public typealias Body = ModifiedContent<ButtonStyleConfiguration.Label, _OpacityModifier>

    private let action: () -> Void
    private let label: Label
    public let _buttonLabelText: String?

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
        self.action = action
        self.label = Text(titleKey)
        self._buttonLabelText = titleKey
    }

    public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
        self._buttonLabelText = nil
    }

    public var body: ModifiedContent<ButtonStyleConfiguration.Label, _OpacityModifier> {
        // Built on pure SAGCore primitives and gesture host triggers [DISENO-SAGUI.md §3 D1]
        let config = ButtonStyleConfiguration(
            isPressed: false,
            label: ButtonStyleConfiguration.Label(label)
        )
        let defaultStyle = DefaultButtonStyle()
        return defaultStyle.makeBody(configuration: config)
    }

    /// Invokes the button's action explicitly.
    public func performAction() {
        action()
    }

    public func _triggerAction() {
        action()
    }
}
