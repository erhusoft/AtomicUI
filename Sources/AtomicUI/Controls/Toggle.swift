import AtomicCore

/// Internal protocol for triggering toggle actions from hosting containers.
public protocol _ToggleActionTrigger {
    @MainActor func _triggerToggle()
}

/// A control that toggles between on and off states (`SwiftUI.Toggle`).
public struct Toggle<Label: View>: View, _ToggleActionTrigger {
    public typealias Body = ModifiedContent<HStack<TupleView<(Label, Spacer, Text)>>, _PressModifier>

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

    public var body: Body {
        let isOn = _isOn
        HStack {
            label
            Spacer()
            Text(isOn.wrappedValue ? "[ON]" : "[OFF]")
        }
        ._onPress { isOn.wrappedValue.toggle() }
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
