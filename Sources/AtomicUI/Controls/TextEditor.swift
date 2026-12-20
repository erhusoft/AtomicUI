import AtomicCore

/// A view that can display and edit longform text (`SwiftUI.TextEditor`).
public struct TextEditor: View {
    @Binding public var text: String
    @State private var editor = _LineEditorState()
    @State private var box = _TextBox()
    @State private var revision = 0
    @Environment(\.colorScheme) private var colorScheme

    public init(text: Binding<String>) {
        self._text = text
    }

    public var body: some View {
        let text = $text
        let editor = $editor
        let revision = $revision
        let box = self.box
        return _EditableText(
            text: text.wrappedValue,
            selection: editor.wrappedValue.selection(in: text.wrappedValue),
            isFocused: editor.wrappedValue.isFocused,
            box: box,
            revision: revision.wrappedValue,
            onSelect: { new, isDragging in
                var new = new
                if isDragging {
                    new.anchor = editor.wrappedValue.selection(in: text.wrappedValue).anchor
                }
                editor.wrappedValue.history.endCoalescing()
                editor.wrappedValue.select(new, in: text.wrappedValue)
            },
            onScroll: { revision.wrappedValue += 1 })
            .padding(.horizontal, 5)
            .background(colorScheme == .dark ? Color(white: 30.0 / 255.0) : Color.white)
            ._onTextInput(
                focus: { editor.wrappedValue.setFocus($0) },
                input: { event in
                    var value = text.wrappedValue
                    var selection = editor.wrappedValue.selection(in: value)
                    if box.move(&selection, for: event) {
                        editor.wrappedValue.history.endCoalescing()
                    } else {
                        editor.wrappedValue.history.apply(
                            event == .submit ? .insert("\n") : event, to: &value, selection: &selection,
                            multiline: true)
                        if value != text.wrappedValue { text.wrappedValue = value }
                    }
                    editor.wrappedValue.select(selection, in: value)
                },
                selection: {
                    editor.wrappedValue.selection(in: text.wrappedValue).selected(in: text.wrappedValue)
                },
                takesReturn: true)
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all text editors (`SwiftUI.TextEditorStyle`).
public protocol TextEditorStyle: Sendable {
}

/// The default text editor style (`SwiftUI.DefaultTextEditorStyle` / `Plain`).
public struct PlainTextEditorStyle: TextEditorStyle {
    public init() {}
}

struct TextEditorStyleKey: EnvironmentKey {
    static let defaultValue: any TextEditorStyle = PlainTextEditorStyle()
}

extension EnvironmentValues {
    var textEditorStyle: any TextEditorStyle {
        get { self[TextEditorStyleKey.self] }
        set { self[TextEditorStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for text editors within this view hierarchy.
    public func textEditorStyle<S: TextEditorStyle>(_ style: S) -> some View {
        environment(\.textEditorStyle, style)
    }
}
