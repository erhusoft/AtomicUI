import SAGCore

/// A control that initiates an action (`SwiftUI.Button`).
public struct Button<Label: View>: View {
    public typealias Body = ModifiedContent<ButtonStyleConfiguration.Label, _OpacityModifier>

    private let action: @MainActor () -> Void
    private let label: Label

    public init(action: @escaping @MainActor () -> Void, @ViewBuilder label: () -> Label) {
        self.action = action
        self.label = label()
    }

    public init(_ titleKey: String, action: @escaping @MainActor () -> Void) where Label == Text {
        self.action = action
        self.label = Text(titleKey)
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
    @MainActor
    public func performAction() {
        action()
    }
}
