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
    /// Whether the label is drawn beside the box; a title given without a prompt is shown inside the empty box instead.
    private var showsLabel = true
    @State private var editor = _LineEditorState()

    public init(
        @ViewBuilder label: () -> Label,
        text: Binding<String>,
        prompt: Text? = nil
    ) {
        self._text = text
        self.prompt = prompt
        self.label = label()
    }

    /// Creates a text field with `prompt` while it is empty, labelled by `label` (`SwiftUI.TextField(text:prompt:label:)`).
    public init(
        text: Binding<String>,
        prompt: Text? = nil,
        @ViewBuilder label: () -> Label
    ) {
        self.init(label: label, text: text, prompt: prompt)
    }

    public init(
        _ titleKey: String,
        text: Binding<String>,
        prompt: Text? = nil
    ) where Label == Text {
        self._text = text
        self.prompt = prompt ?? Text(titleKey)
        self.label = Text(titleKey)
        self.showsLabel = prompt != nil
    }

    public var body: some View {
        _LineEditor(label: label, showsLabel: showsLabel, text: $text, prompt: prompt?.storage.description ?? "", isSecure: false,
                    state: $editor)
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

/// What a text input remembers: whether it has the keyboard and where its cursor is.
struct _LineEditorState {
    var isFocused = false
    /// `nil` while the cursor is at the end, so that it stays there when the text changes from outside.
    var selection: _TextSelection?
    let scroll = _LineScroll()
    let history = _TextHistory()

    func selection(in text: String) -> _TextSelection {
        (selection ?? _TextSelection(anchor: text.count, head: text.count)).clamped(to: text.count)
    }

    mutating func select(_ new: _TextSelection, in text: String) {
        selection = new.isEmpty && new.head >= text.count ? nil : new
    }
}

/// The box of a text input, shared by the fields.
struct _LineEditor<Label: View>: View {
    let label: Label
    var showsLabel = true
    let text: Binding<String>
    let prompt: String
    let isSecure: Bool
    let state: Binding<_LineEditorState>
    @Environment(\.textFieldStyle) private var style
    @Environment(\.controlSize) private var controlSize

    var body: some View {
        let text = text
        let state = state
        let isSecure = isSecure
        let plain = style is PlainTextFieldStyle
        let square = style is SquareBorderTextFieldStyle
        let padding = controlSize.controlPadding
        return HStack(spacing: 8) {
            if showsLabel { label }
            _EditableLine(
                text: text.wrappedValue, prompt: prompt, isSecure: isSecure,
                selection: state.wrappedValue.selection(in: text.wrappedValue),
                isFocused: state.wrappedValue.isFocused, scroll: state.wrappedValue.scroll,
                onSelect: { new, isDragging in
                    var new = new
                    if isDragging {
                        new.anchor = state.wrappedValue.selection(in: text.wrappedValue).anchor
                    }
                    state.wrappedValue.select(new, in: text.wrappedValue)
                })
                .frame(maxWidth: .infinity, alignment: .leading)
        }
        .padding(.horizontal, plain ? 0 : padding.horizontal - 2)
        .padding(.vertical, plain ? 0 : padding.vertical + 1)
        .background(
            _WithControlPalette { palette in
                if square {
                    Rectangle().fill(palette.field)
                } else if !plain {
                    RoundedRectangle(cornerRadius: 6).fill(palette.field)
                }
            }
        )
        .overlay(
            _WithControlPalette { palette in
                if square {
                    Rectangle().stroke(palette.fieldBorder, lineWidth: 1)
                } else if !plain {
                    RoundedRectangle(cornerRadius: 6).stroke(palette.fieldBorder, lineWidth: 1)
                }
            }
        )
        ._onTextInput(
            focus: { state.wrappedValue.isFocused = $0 },
            input: { event in
                var value = text.wrappedValue
                var selection = state.wrappedValue.selection(in: value)
                state.wrappedValue.history.apply(event, to: &value, selection: &selection)
                if value != text.wrappedValue { text.wrappedValue = value }
                state.wrappedValue.select(selection, in: value)
            },
            selection: {
                isSecure ? nil : state.wrappedValue.selection(in: text.wrappedValue).selected(in: text.wrappedValue)
            })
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
