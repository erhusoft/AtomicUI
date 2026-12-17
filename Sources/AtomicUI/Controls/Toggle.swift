import AtomicCore

/// Internal protocol for triggering toggle actions from hosting containers.
public protocol _ToggleActionTrigger {
    @MainActor func _triggerToggle()
}

/// A control that toggles between on and off states (`SwiftUI.Toggle`).
public struct Toggle<Label: View>: View, _ToggleActionTrigger {
    @Environment(\.toggleStyle) private var toggleStyle: any ToggleStyle
    @Binding private var isOn: Bool
    private let label: Label

    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self._isOn = isOn
        self.label = label()
    }

    public init(_ titleKey: String, isOn: Binding<Bool>) where Label == Text {
        self._isOn = isOn
        self.label = Text(titleKey)
    }

    public var body: some View {
        let configuration = ToggleStyleConfiguration(isOn: $isOn, label: ToggleStyleConfiguration.Label(label))
        func open<Style: ToggleStyle>(_ style: Style) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
        return _openExistential(toggleStyle, do: open)
    }

    /// Toggles the underlying state binding.
    @MainActor
    public func toggle() {
        isOn.toggle()
    }

    @MainActor
    public func _triggerToggle() {
        toggle()
    }
}
