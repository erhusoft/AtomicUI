import Foundation
@_spi(Host) import AtomicCore

/// A view that can display and edit longform text (`SwiftUI.TextEditor`).
public struct TextEditor: _RemoveGlobalActorIsolation, View {
    @Binding public var text: String
    @State private var editor = _LineEditorState()
    @State private var box = _TextBox()
    @State private var revision = 0
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.font) private var font
    @Environment(\._scrollerGutter) private var gutter
    @Environment(\.isScrollEnabled) private var isScrollEnabled
    @Environment(\.verticalScrollBounceBehavior) private var bounceBehavior

    private var selection: Binding<TextSelection?>?
    private var attributed: Binding<AttributedString>?
    private var attributedSelection: Binding<AttributedTextSelection>?

    public init(text: Binding<String>) {
        self._text = text
    }

    /// An editor that tells what is selected in it (`SwiftUI.TextEditor.init(text:selection:)`).
    public init(text: Binding<String>, selection: Binding<TextSelection?>) {
        self.init(text: text)
        self.selection = selection
    }

    /// An editor of a text whose characters have their own look; what is typed takes the look of what is before it
    /// (`SwiftUI.TextEditor.init(text:selection:)`).
    public init(text: Binding<AttributedString>, selection: Binding<AttributedTextSelection>? = nil) {
        self.init(text: Binding(get: { String(text.wrappedValue.characters) }, set: { new in
            let typing = selection?.wrappedValue.typingAttributes(in: text.wrappedValue)
            text.wrappedValue = text.wrappedValue.replacingCharacters(with: new, typing: typing)
        }))
        attributed = text
        attributedSelection = selection
    }

    /// What is selected, as who gave the selection says, or as it was left.
    private func selected() -> _TextSelection {
        let own = editor.selection(in: text)
        let given = selection?.wrappedValue.map { $0.offsets(in: text) }
            ?? attributed.flatMap { text in attributedSelection?.wrappedValue.offsets(in: text.wrappedValue) }
        guard let given else { return own }
        return own.range == given.range ? own : given
    }

    private func select(_ new: _TextSelection, in value: String) {
        editor.select(new, in: value)
        if let selection {
            let chosen = TextSelection(new, in: value)
            if selection.wrappedValue != chosen { selection.wrappedValue = chosen }
        }
        if let attributed, let attributedSelection {
            let chosen = AttributedTextSelection(new, in: attributed.wrappedValue)
            if attributedSelection.wrappedValue.offsets(in: attributed.wrappedValue).range != new.range {
                attributedSelection.wrappedValue = chosen
            }
        }
    }

    public var body: some View {
        let text = $text
        let editor = $editor
        let revision = $revision
        let box = self.box
        return _EditableText(
            text: text.wrappedValue,
            selection: selected(),
            isFocused: editor.wrappedValue.isFocused,
            box: box,
            revision: revision.wrappedValue,
            onSelect: { new, isDragging in
                var new = new
                if isDragging {
                    new.anchor = selected().anchor
                }
                editor.wrappedValue.history.endCoalescing()
                select(new, in: text.wrappedValue)
            },
            onScroll: { revision.wrappedValue += 1 },
            attributed: attributed?.wrappedValue,
            isScrollDisabled: !isScrollEnabled, bounces: bounceBehavior != .basedOnSize)
            // The font of an AppKit text view that was given none.
            .font(font ?? .custom("Helvetica", size: 12))
            .padding(.horizontal, 5)
            .background(colorScheme == .dark ? Color(white: 30.0 / 255.0) : Color.white)
            .padding(.trailing, gutter)
            .background(alignment: .trailing) { scrollerStrip }
            .compositingGroup()
            ._expanding(.horizontal)
            ._onTextInput(
                focus: { editor.wrappedValue.setFocus($0) },
                input: { event in
                    var value = text.wrappedValue
                    var selection = selected()
                    if box.move(&selection, for: event) {
                        editor.wrappedValue.history.endCoalescing()
                    } else {
                        editor.wrappedValue.history.apply(
                            event == .submit ? .insert("\n") : event, to: &value, selection: &selection,
                            multiline: true)
                        if value != text.wrappedValue { text.wrappedValue = value }
                    }
                    select(selection, in: value)
                },
                selection: {
                    selected().selected(in: text.wrappedValue)
                },
                takesReturn: true)
            ._accessible(as: {
                var details = _AccessibilityDetails()
                details.role = .textArea
                details.value = text.wrappedValue
                details.setValue = { new in
                    editor.wrappedValue.history.endCoalescing()
                    text.wrappedValue = new
                    select(_TextSelection(anchor: new.count, head: new.count), in: new)
                }
                details.text = _AccessibilityText(
                    text: { text.wrappedValue }, selection: { selected().range },
                    select: { range in
                        editor.wrappedValue.history.endCoalescing()
                        select(_TextSelection(anchor: range.lowerBound, head: range.upperBound), in: text.wrappedValue)
                    },
                    replaceSelection: { new in
                        var value = text.wrappedValue
                        var selection = selected()
                        editor.wrappedValue.history.apply(.insert(new), to: &value, selection: &selection, multiline: true)
                        text.wrappedValue = value
                        select(selection, in: value)
                    },
                    lineStarts: { box.lineStarts })
                return details
            }())
            ._accessibilityContainer(.scrollArea)
    }
}

extension AttributedString {
    /// This text with `new` as its characters: those that stay keep their look, and the new ones take `typing` or the
    /// look of the one before them.
    func replacingCharacters(with new: String, typing: AttributeContainer?) -> AttributedString {
        let old = Array(characters), new = Array(new)
        let limit = Swift.min(old.count, new.count)
        var head = 0
        while head < limit, old[head] == new[head] { head += 1 }
        var tail = 0
        while tail < limit - head, old[old.count - 1 - tail] == new[new.count - 1 - tail] { tail += 1 }
        let start = characters.index(startIndex, offsetBy: head)
        let end = characters.index(startIndex, offsetBy: old.count - tail)
        let look = typing ?? (old.isEmpty ? AttributeContainer()
            : runs[head > 0 ? characters.index(before: start) : startIndex].attributes)
        var result = self
        result.replaceSubrange(start..<end, with: AttributedString(String(new[head..<(new.count - tail)]), attributes: look))
        return result
    }
}

extension TextEditor {
    /// The strip of the scroll bar, there even when the text fits.
    private var scrollerStrip: some View {
        let light = colorScheme != .dark
        return Color(white: light ? 248.0 / 255.0 : 0, opacity: light ? 1 : 0.012)
            .overlay(alignment: .leading) {
                Color(white: light ? 232.0 / 255.0 : 0, opacity: light ? 1 : 0).frame(width: 1)
            }
            .frame(width: gutter)
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all text editors (`SwiftUI.TextEditorStyle`).
@MainActor @preconcurrency public protocol TextEditorStyle: Sendable {
}

/// The default text editor style (`SwiftUI.DefaultTextEditorStyle` / `Plain`).
public struct PlainTextEditorStyle: _RemoveGlobalActorIsolation, TextEditorStyle {
    public init() {}
}

nonisolated extension TextEditorStyle where Self == PlainTextEditorStyle {
    /// Without a frame (`SwiftUI.TextEditorStyle.plain`).
    public static var plain: PlainTextEditorStyle { PlainTextEditorStyle() }
}

extension AutomaticTextEditorStyle: TextEditorStyle {}

nonisolated extension TextEditorStyle where Self == AutomaticTextEditorStyle {
    public static var automatic: AutomaticTextEditorStyle { AutomaticTextEditorStyle() }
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

nonisolated extension View {
    /// Sets the style for text editors within this view hierarchy. On a Mac they all look the same, as in SwiftUI.
    public func textEditorStyle<S: TextEditorStyle>(_ style: S) -> some View {
        environment(\.textEditorStyle, style)
    }
}
