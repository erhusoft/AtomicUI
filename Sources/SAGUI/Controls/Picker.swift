import SAGCore

/// A control for selecting from a set of mutually exclusive values (`SwiftUI.Picker`).
public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: View {
    public typealias Body = HStack<TupleView<(Label, Spacer, Content)>>

    @Binding private var selection: SelectionValue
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

    public var body: HStack<TupleView<(Label, Spacer, Content)>> {
        HStack {
            label
            Spacer()
            content
        }
    }

    /// Selects a new value.
    @MainActor
    public func select(_ value: SelectionValue) {
        selection = value
    }
}
