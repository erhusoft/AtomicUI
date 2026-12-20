import AtomicCore

/// A control for selecting from a set of mutually exclusive values (`SwiftUI.Picker`).
public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: View {
    @Environment(\.pickerStyle) private var pickerStyle: any PickerStyle
    @Binding private var selection: SelectionValue
    @State private var pressedOption: AnyHashable?
    @State private var hoveredOption: AnyHashable?
    private let label: Label
    private let content: Content

    public init(
        selection: Binding<SelectionValue>,
        @ViewBuilder label: () -> Label,
        @ViewBuilder content: () -> Content
    ) {
        self._selection = selection
        self.label = label()
        self.content = content()
    }

    public init(
        _ titleKey: String,
        selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self._selection = selection
        self.label = Text(titleKey)
        self.content = content()
    }

    public var body: some View {
        let title = String(describing: selection)
        let config = PickerStyleConfiguration(
            label: PickerStyleConfiguration.Label(label),
            content: PickerStyleConfiguration.Content(content),
            selectedTitle: title
        )
        var choices = _OptionSelection(selected: AnyHashable(selection)) { tag in
            if let value = tag.base as? SelectionValue { selection = value }
        }
        choices.pressed = pressedOption
        choices.hovered = hoveredOption
        choices.press = { tag, inside in
            if inside { pressedOption = tag }
            else if pressedOption == tag { pressedOption = nil }
        }
        choices.hover = { tag, inside in
            if inside { hoveredOption = tag }
            else if hoveredOption == tag { hoveredOption = nil }
        }
        return AnyView(pickerStyle.makeBody(configuration: config))._optionSelection(choices)
    }

    /// Selects a new value.
    @MainActor
    public func select(_ value: SelectionValue) {
        selection = value
    }
}

private extension PickerStyle {
    func makeBody(configuration: PickerStyleConfiguration) -> AnyView {
        let erased = (self as any PickerStyle)
        func open<S: PickerStyle>(_ style: S) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
        return _openExistential(erased, do: open)
    }
}
