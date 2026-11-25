import SAGCore

/// A control that displays an editable text interface (`SwiftUI.TextField`).
public struct TextField<Label: View>: View {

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

    public var body: some View {
        HStack(spacing: 8) {
            label
            Text(text.isEmpty ? (prompt?.storage.description ?? "") : text)
                .opacity(text.isEmpty ? 0.5 : 1.0)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(white: 0.97))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color(white: 0.82), lineWidth: 1)
        )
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
