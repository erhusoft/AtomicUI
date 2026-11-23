import SAGCore

/// A control that toggles between on and off states (`SwiftUI.Toggle`).
public struct Toggle<Label: View>: View {
    public typealias Body = HStack<TupleView<(Label, Spacer, Text)>>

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

    public var body: HStack<TupleView<(Label, Spacer, Text)>> {
        HStack {
            label
            Spacer()
            Text(isOn ? "[ON]" : "[OFF]")
        }
    }

    /// Toggles the underlying state binding.
    @MainActor
    public func toggle() {
        isOn.toggle()
    }
}
