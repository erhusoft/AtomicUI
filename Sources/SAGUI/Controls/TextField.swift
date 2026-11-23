import SAGCore

/// A control that displays an editable text interface (`SwiftUI.TextField`).
public struct TextField<Label: View>: View {
    public typealias Body = HStack<TupleView<(Label, Text)>>

    @Binding private var text: String
    private let prompt: Text?
    private let label: Label

    public init(
        @ViewBuilder label: () -> Label,
        text: Binding<String>,
        prompt: Text? = nil
    ) {
        self._text = text
        self.prompt = prompt
        self.label = label()
    }

    public init(
        _ titleKey: String,
        text: Binding<String>,
        prompt: Text? = nil
    ) where Label == Text {
        self._text = text
        self.prompt = prompt
        self.label = Text(titleKey)
    }

    public var body: HStack<TupleView<(Label, Text)>> {
        HStack {
            label
            Text(text.isEmpty ? (prompt?.storage.description ?? "") : text)
        }
    }
}

extension Text.Storage: @retroactive CustomStringConvertible {
    public var description: String {
        switch self {
        case let .verbatim(str):
            return str
        case let .combined(first, second):
            return first.storage.description + second.storage.description
        }
    }
}
