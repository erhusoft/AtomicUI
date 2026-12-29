import AtomicGraph
@_spi(Host) import AtomicCore

/// Internal protocol for triggering button actions from hosting containers.
public protocol _ButtonActionTrigger {
    var _buttonLabelText: String? { get }
    func _triggerAction()
}

/// Holds a button's latest action closure by reference so updating only the action closure does not invalidate
/// the styled label subtree when the label, role, and style inputs are unchanged.
private final class _ButtonActionBox: @unchecked Sendable {
    var action: () -> Void

    init(_ action: @escaping () -> Void) {
        self.action = action
    }

    func perform() {
        action()
    }
}

/// Projects a `Button` onto its visual inputs while updating the shared action box in place.
private struct _ButtonVisualRule<Label: View>: Rule {
    let source: Attribute<Button<Label>>
    let actionBox: _ButtonActionBox

    var value: _ButtonVisual<Label> {
        let button = source.value
        actionBox.action = button._action
        return _ButtonVisual(
            label: button._label,
            role: button._role,
            styleInUse: button._styleInUse,
            actionBox: actionBox
        )
    }
}

private struct _ButtonVisual<Label: View>: _RemoveGlobalActorIsolation, View {
    let label: Label
    let role: ButtonRole?
    let styleInUse: Any.Type?
    let actionBox: _ButtonActionBox

    @Environment(\.buttonStyle) private var style
    @Environment(\.primitiveButtonStyle) private var primitiveStyle
    @Environment(\._isInMenu) private var isInMenu
    @Environment(\.buttonRepeatBehavior) private var repeatBehavior
    @Environment(\.buttonSizing) private var buttonSizing
    @State private var isPressed = false

    var body: some View {
        // A menu shows its items its own way, whatever the style.
        if isInMenu { return AnyView(label._menuItem(isSplit: _viewSplits(Label.self), action: actionBox.perform)) }
        let sizedLabel: AnyView = buttonSizing == .flexible
            ? AnyView(label.frame(maxWidth: .infinity))
            : AnyView(label)
        // A primitive style draws the button and handles the interaction itself.
        if let primitiveStyle, styleInUse != type(of: primitiveStyle) {
            var configuration = PrimitiveButtonStyleConfiguration(label: sizedLabel, role: role, trigger: actionBox.perform)
            configuration.styleInUse = type(of: primitiveStyle)
            return AnyView(Self.styled(primitiveStyle, configuration))
        }
        let config = ButtonStyleConfiguration(
            isPressed: isPressed,
            label: ButtonStyleConfiguration.Label(sizedLabel),
            role: role
        )
        // It is pressed on what the style draws, and those of the system anywhere in their frame.
        return AnyView(Self.styled(style, config)
            ._onPress(isCancel: role == .cancel, isOnContent: !(style is any _FramedLook), repeats: repeatBehavior == .enabled,
                      pressing: { isPressed = $0 }, perform: actionBox.perform))
    }

    private static func styled<S: PrimitiveButtonStyle>(_ style: S, _ configuration: PrimitiveButtonStyleConfiguration) -> AnyView {
        AnyView(onMain({ $0.0.makeBody(configuration: $0.1) }, (style, configuration)))
    }

    private static func styled<S: ButtonStyle>(_ style: S, _ configuration: ButtonStyleConfiguration) -> AnyView {
        AnyView(onMain({ $0.0.makeBody(configuration: $0.1) }, (style, configuration)))
    }
}

/// A control that initiates an action (`SwiftUI.Button`).
public struct Button<Label: View>: _RemoveGlobalActorIsolation, View, _ButtonActionTrigger {
    fileprivate let _action: () -> Void
    fileprivate let _label: Label
    public let _buttonLabelText: String?
    fileprivate var _role: ButtonRole?
    /// The style that draws the button it was made from, if a style made it.
    fileprivate var _styleInUse: Any.Type?

    public init(action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self._action = action
        self._label = label()
        self._buttonLabelText = nil
    }

    private init(_ title: Text, _ label: Label, _ role: ButtonRole?, _ action: @escaping () -> Void) {
        self._role = role
        self._action = action
        self._label = label
        self._buttonLabelText = title.rawString
    }

    public init(_ titleKey: LocalizedStringKey, action: @escaping () -> Void) where Label == Text {
        self.init(titleKey, role: nil, action: action)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, action: @escaping () -> Void) where Label == Text {
        self.init(title, role: nil, action: action)
    }

    public init(_ titleKey: LocalizedStringKey, role: ButtonRole?, action: @escaping () -> Void) where Label == Text {
        let title = Text(titleKey)
        self.init(title, title, role, action)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, role: ButtonRole?, action: @escaping () -> Void) where Label == Text {
        let title = Text(title)
        self.init(title, title, role, action)
    }

    /// The button a style is given, to draw it with something around (`SwiftUI.Button.init(_:)`).
    public init(_ configuration: PrimitiveButtonStyleConfiguration) where Label == PrimitiveButtonStyleConfiguration.Label {
        self._role = configuration.role
        self._action = configuration.trigger
        self._label = configuration.label
        self._buttonLabelText = nil
        self._styleInUse = configuration.styleInUse
    }

    public init(role: ButtonRole?, action: @escaping () -> Void, @ViewBuilder label: () -> Label) {
        self._role = role
        self._action = action
        self._label = label()
        self._buttonLabelText = nil
    }

    public var body: some View {
        _ButtonVisual(label: _label, role: _role, styleInUse: _styleInUse, actionBox: _ButtonActionBox(_action))
    }

    nonisolated public static func _makeView(
        view: _GraphValue<Button<Label>>,
        inputs: _ViewInputs
    ) -> _ViewOutputs {
        let actionBox = _ButtonActionBox {}
        let visual = inputs.owner.apply {
            Attribute(_ButtonVisualRule(source: view.value, actionBox: actionBox))
        }
        return _ButtonVisual<Label>._makeView(view: _GraphValue(value: visual), inputs: inputs)
    }

    /// Creates a button with a title and a system symbol.
    public init(_ titleKey: LocalizedStringKey, systemImage: String, action: @escaping () -> Void)
    where Label == AtomicUI.Label<Text, Image> {
        self.init(titleKey, systemImage: systemImage, role: nil, action: action)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, action: @escaping () -> Void)
    where Label == AtomicUI.Label<Text, Image> {
        self.init(title, systemImage: systemImage, role: nil, action: action)
    }

    public init(_ titleKey: LocalizedStringKey, systemImage: String, role: ButtonRole?, action: @escaping () -> Void)
    where Label == AtomicUI.Label<Text, Image> {
        self.init(Text(titleKey), AtomicUI.Label(titleKey, systemImage: systemImage), role, action)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, role: ButtonRole?, action: @escaping () -> Void)
    where Label == AtomicUI.Label<Text, Image> {
        self.init(Text(title), AtomicUI.Label(title, systemImage: systemImage), role, action)
    }

    /// Invokes the button's action explicitly.
    public func performAction() {
        _action()
    }

    public func _triggerAction() {
        _action()
    }
}
