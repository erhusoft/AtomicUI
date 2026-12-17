import AtomicCore
#if os(macOS)
import AppKit
#elseif os(Windows)
import AtomicKit
#endif

/// A control that displays an editable text interface (`SwiftUI.TextField`).
public struct TextField<Label: View>: View {

    @Binding private var text: String
    private let prompt: Text?
    private let label: Label
    @State private var isFocused = false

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
        let binding = _text
        let isFocused = _isFocused
        return HStack(spacing: 8) {
            label
            HStack(spacing: 0) {
                if text.isEmpty {
                    Text(prompt?.storage.description ?? "")
                        .opacity(0.45)
                } else {
                    Text(text)
                }
                // Cursor blinking representation
                Rectangle()
                    .fill(Color.accentColor)
                    .frame(width: 1.5, height: 14)
                    .opacity(isFocused.wrappedValue ? 0.85 : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, 8)
        .padding(.vertical, 5)
        .background(
            RoundedRectangle(cornerRadius: 6)
                .fill(Color(white: 0.98))
        )
        .overlay(
            RoundedRectangle(cornerRadius: 6)
                .stroke(Color(white: 0.82), lineWidth: 1)
        )
        ._onTextInput(focus: { isFocused.wrappedValue = $0 }) { event in
            switch event {
            case .insert(let typed):
                // A single line: no control characters or line breaks.
                let printable = String(typed.unicodeScalars.filter { $0.properties.generalCategory != .control })
                binding.wrappedValue += printable
            case .deleteBackward:
                if !binding.wrappedValue.isEmpty { binding.wrappedValue.removeLast() }
            case .submit, .focusNext, .focusPrevious:
                // Handled before reaching the field.
                break
            }
        }
    }

    #if os(macOS) || os(Windows)
    /// Pastes text from the system clipboard into this textfield. Linux clipboard integration is pending.
    @MainActor
    public func pasteFromClipboard() {
        if let clipboardString = NSPasteboard.general.string(forType: .string) {
            text.append(clipboardString)
        }
    }
    #endif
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
