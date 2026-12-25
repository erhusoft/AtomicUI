import Foundation
@_spi(Host) import AtomicCore
import AtomicKit
import AtomicRender

/// A control that displays an editable text interface (`SwiftUI.TextField`).
public struct TextField<Label: View>: _RemoveGlobalActorIsolation, View {

    @Binding private var text: String
    private let prompt: Text?
    private let label: Label
    /// Whether the label is drawn beside the box; a title given without a prompt is shown inside the empty box instead.
    private var showsLabel = true
    /// Whether the text goes on in more lines instead of moving to the side.
    private var axis = Axis.horizontal
    private var selection: Binding<TextSelection?>?
    /// Takes what was typed once it is finished, for a field of a value that is not a text.
    private var commit: ((String) -> Void)?
    @State private var editor = _LineEditorState()
    /// What is being typed and is not a value yet.
    @State private var draft: String?

    private init(_ text: Binding<String>, _ prompt: Text?, _ label: Label, showsLabel: Bool = true,
                 axis: Axis = .horizontal, selection: Binding<TextSelection?>? = nil, commit: ((String) -> Void)? = nil) {
        self._text = text
        // A text that labels the field is what an empty one shows, unless there is a prompt.
        let title = prompt == nil ? label as? Text : nil
        self.prompt = prompt ?? title
        self.label = label
        self.showsLabel = showsLabel
        self.axis = axis
        self.selection = selection
        self.commit = commit
    }

    /// The text of a value, and what makes a value of a text when it can be read.
    private static func text<V>(of value: Binding<V>, _ string: @escaping (V) -> String,
                                parse: @escaping (String) -> V?) -> (Binding<String>, (String) -> Void) {
        (Binding(get: { string(value.wrappedValue) }, set: { _ in }), { typed in
            if let new = parse(typed) { value.wrappedValue = new }
        })
    }

    public init(@ViewBuilder label: () -> Label, text: Binding<String>, prompt: Text? = nil) {
        self.init(text, prompt, label())
    }

    /// Creates a text field with `prompt` while it is empty, labelled by `label` (`SwiftUI.TextField(text:prompt:label:)`).
    public init(text: Binding<String>, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(text, prompt, label())
    }

    /// A field that, with a vertical axis, grows with the lines of its text.
    public init(text: Binding<String>, prompt: Text? = nil, axis: Axis, @ViewBuilder label: () -> Label) {
        self.init(text, prompt, label(), axis: axis)
    }

    public init(text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil, axis: Axis? = nil,
                @ViewBuilder label: () -> Label) {
        self.init(text, prompt, label(), axis: axis ?? .horizontal, selection: selection)
    }

    /// A field for a value written with a format; it is read when the field is submitted or left.
    public init<F: ParseableFormatStyle>(value: Binding<F.FormatInput>, format: F, prompt: Text? = nil,
                                         @ViewBuilder label: () -> Label) where F.FormatOutput == String {
        let (text, commit) = Self.text(of: value, { format.format($0) }) { try? format.parseStrategy.parse($0) }
        self.init(text, prompt, label(), commit: commit)
    }

    /// The same for a value that may be missing: an empty field has none.
    public init<F: ParseableFormatStyle>(value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil,
                                         @ViewBuilder label: () -> Label) where F.FormatOutput == String {
        let (text, commit) = Self.optionalText(value, format)
        self.init(text, prompt, label(), commit: commit)
    }

    private static func optionalText<F: ParseableFormatStyle>(_ value: Binding<F.FormatInput?>, _ format: F)
    -> (Binding<String>, (String) -> Void) where F.FormatOutput == String {
        text(of: value, { $0.map { format.format($0) } ?? "" }) { typed in
            typed.isEmpty ? .some(nil) : (try? format.parseStrategy.parse(typed)).map { .some($0) }
        }
    }

    public init<V>(value: Binding<V>, formatter: Formatter, prompt: Text? = nil, @ViewBuilder label: () -> Label) {
        let (text, commit) = Self.text(of: value, formatter)
        self.init(text, prompt, label(), commit: commit)
    }

    private static func text<V>(of value: Binding<V>, _ formatter: Formatter) -> (Binding<String>, (String) -> Void) {
        text(of: value, { formatter.string(for: $0) ?? "" }) { typed in
            #if canImport(Darwin)
            var object: AnyObject?
            guard formatter.getObjectValue(&object, for: typed, errorDescription: nil) else { return nil }
            return object as? V
            #else
            _object(formatter, typed) as? V
            #endif
        }
    }

    /// What the older initializers of `SwiftUI.TextField` are given to run.
    private var callbacks: _FieldCallbacks?

    public var body: some View {
        if let callbacks {
            field.modifier(callbacks.modifier(isEditing: editor.isFocused))
        } else {
            field
        }
    }

    @ViewBuilder private var field: some View {
        let source = $text, draft = $draft, commit = commit
        let text = commit == nil ? source
            : Binding(get: { draft.wrappedValue ?? source.wrappedValue }, set: { draft.wrappedValue = $0 })
        _LineEditor(label: label, showsLabel: showsLabel, text: text, prompt: prompt?.storage.description ?? "",
                    isSecure: false, state: $editor, axis: axis, selection: selection, onCommit: commit.map { commit in {
                        guard let typed = draft.wrappedValue else { return }
                        commit(typed)
                        draft.wrappedValue = nil
                    } }, onSetValue: commit)
    }

    #if os(macOS) || os(Windows)
    /// Pastes text from the system clipboard into this textfield. Linux clipboard integration is pending.
    @MainActor @preconcurrency
    public func pasteFromClipboard() {
        if let clipboardString = AtomicKit.NSPasteboard.general.string(forType: .string) {
            text.append(clipboardString)
        }
    }
    #endif
}

/// Runs when the editing of a field begins and ends, and when it is submitted.
struct _FieldCallbacks {
    var onEditingChanged: ((Bool) -> Void)?
    var onCommit: (() -> Void)?

    func modifier(isEditing: Bool) -> Modifier { Modifier(callbacks: self, isEditing: isEditing) }

    struct Modifier: _RemoveGlobalActorIsolation, ViewModifier {
        let callbacks: _FieldCallbacks
        let isEditing: Bool

        func body(content: Content) -> some View {
            content
                .onSubmit { callbacks.onCommit?() }
                .onChange(of: isEditing) { _, isEditing in callbacks.onEditingChanged?(isEditing) }
        }
    }
}

// The older initializers, with what to run in place of `onSubmit` and `focused`.
extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onEditingChanged: @escaping (Bool) -> Void,
                onCommit: @escaping () -> Void) {
        self.init(titleKey, text: text)
        callbacks = _FieldCallbacks(onEditingChanged: onEditingChanged, onCommit: onCommit)
    }

    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onEditingChanged: @escaping (Bool) -> Void) {
        self.init(titleKey, text: text)
        callbacks = _FieldCallbacks(onEditingChanged: onEditingChanged)
    }

    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, onCommit: @escaping () -> Void) {
        self.init(titleKey, text: text)
        callbacks = _FieldCallbacks(onCommit: onCommit)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, onEditingChanged: @escaping (Bool) -> Void,
                                   onCommit: @escaping () -> Void) {
        self.init(title, text: text)
        callbacks = _FieldCallbacks(onEditingChanged: onEditingChanged, onCommit: onCommit)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, onEditingChanged: @escaping (Bool) -> Void) {
        self.init(title, text: text)
        callbacks = _FieldCallbacks(onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, onCommit: @escaping () -> Void) {
        self.init(title, text: text)
        callbacks = _FieldCallbacks(onCommit: onCommit)
    }

    public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter,
                   onEditingChanged: @escaping (Bool) -> Void = { _ in }, onCommit: @escaping () -> Void) {
        self.init(titleKey, value: value, formatter: formatter)
        callbacks = _FieldCallbacks(onEditingChanged: onEditingChanged, onCommit: onCommit)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V>(_ title: S, value: Binding<V>, formatter: Formatter,
                                      onEditingChanged: @escaping (Bool) -> Void = { _ in }, onCommit: @escaping () -> Void) {
        self.init(title, value: value, formatter: formatter)
        callbacks = _FieldCallbacks(onEditingChanged: onEditingChanged, onCommit: onCommit)
    }
}

extension TextField where Label == Text {
    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text? = nil) {
        let title = Text(titleKey)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text? = nil) {
        let title = Text(title)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil)
    }

    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, prompt: Text? = nil, axis: Axis) {
        let title = Text(titleKey)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, axis: axis)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, prompt: Text? = nil, axis: Axis) {
        let title = Text(title)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, axis: axis)
    }

    public init(_ titleKey: LocalizedStringKey, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil,
                axis: Axis? = nil) {
        let title = Text(titleKey)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, axis: axis ?? .horizontal,
                  selection: selection)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, text: Binding<String>, selection: Binding<TextSelection?>, prompt: Text? = nil,
                axis: Axis? = nil) {
        let title = Text(title)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, axis: axis ?? .horizontal,
                  selection: selection)
    }

    public init<F: ParseableFormatStyle>(_ titleKey: LocalizedStringKey, value: Binding<F.FormatInput>, format: F, prompt: Text? = nil) where F.FormatOutput == String {
        let (text, commit) = Self.text(of: value, { format.format($0) }) { try? format.parseStrategy.parse($0) }
        let title = Text(titleKey)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, commit: commit)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, F: ParseableFormatStyle>(_ title: S, value: Binding<F.FormatInput>, format: F, prompt: Text? = nil) where F.FormatOutput == String {
        let (text, commit) = Self.text(of: value, { format.format($0) }) { try? format.parseStrategy.parse($0) }
        let title = Text(title)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, commit: commit)
    }

    public init<F: ParseableFormatStyle>(_ titleKey: LocalizedStringKey, value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil) where F.FormatOutput == String {
        let (text, commit) = Self.optionalText(value, format)
        let title = Text(titleKey)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, commit: commit)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, F: ParseableFormatStyle>(_ title: S, value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil) where F.FormatOutput == String {
        let (text, commit) = Self.optionalText(value, format)
        let title = Text(title)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, commit: commit)
    }

    public init<V>(_ titleKey: LocalizedStringKey, value: Binding<V>, formatter: Formatter, prompt: Text? = nil) {
        let (text, commit) = Self.text(of: value, formatter)
        let title = Text(titleKey)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, commit: commit)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, V>(_ title: S, value: Binding<V>, formatter: Formatter, prompt: Text? = nil) {
        let (text, commit) = Self.text(of: value, formatter)
        let title = Text(title)
        self.init(text, prompt ?? title, title, showsLabel: prompt != nil, commit: commit)
    }
}

/// What a text input remembers: whether it has the keyboard and where its cursor is.
struct _LineEditorState {
    var isFocused = false
    /// `nil` while the cursor is at the end, so that it stays there when the text changes from outside.
    var selection: _TextSelection?
    let scroll = _LineScroll()
    let history = _TextHistory()
    /// The lines of a text of several ones, as last shown.
    let box = _TextBox()
    /// Changes when the wheel has moved the text, so that it is drawn again.
    var revision = 0

    mutating func setFocus(_ focused: Bool) {
        if isFocused != focused { history.endCoalescing() }
        isFocused = focused
    }

    func selection(in text: String) -> _TextSelection {
        (selection ?? _TextSelection(anchor: text.count, head: text.count)).clamped(to: text.count)
    }

    mutating func select(_ new: _TextSelection, in text: String) {
        selection = new.isEmpty && new.head >= text.count ? nil : new
    }
}

/// The box of a text input, shared by the fields.
struct _LineEditor<Label: View>: _RemoveGlobalActorIsolation, View {
    let label: Label
    var showsLabel = true
    let text: Binding<String>
    let prompt: String
    let isSecure: Bool
    let state: Binding<_LineEditorState>
    var axis = Axis.horizontal
    var selection: Binding<TextSelection?>?
    /// Runs when the text is submitted and when the field is left.
    var onCommit: (() -> Void)?
    /// Hears the text that was put whole in the field, and not typed, which a format reads at once.
    var onSetValue: ((String) -> Void)?
    @Environment(\.textFieldStyle) private var style
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.font) private var font

    @Environment(\._formLayout) private var form
    @Environment(\._textSuggestions) private var suggestions

    /// The box, with what it suggests under it.
    @ViewBuilder private var field: some View {
        let box = box._fieldWidth(ideal: isSecure ? 0 : nil)
        if let suggestions, !isSecure { box.modifier(_Suggesting(suggestions: suggestions, text: text)) } else { box }
    }

    var body: some View {
        #if os(macOS)
        // Outside a form the label of a field is only read by accessibility on the Mac: the title without a prompt is
        // the placeholder of the empty box.
        if form == .none || form == .listRow {
            field
        } else {
            _LabeledControl(label) {
                field
                    .multilineTextAlignment(form == .grouped ? .trailing : alignment)
            }
        }
        #else
        HStack(spacing: 8) {
            if showsLabel { label }
            field
        }
        #endif
    }

    @Environment(\.multilineTextAlignment) private var alignment
    @Environment(\._isInToolbar) private var isInToolbar

    private func accessibility(_ selected: @escaping () -> _TextSelection,
                               _ select: @escaping (_TextSelection, String) -> Void) -> _AccessibilityDetails {
        let text = text, state = state, isSecure = isSecure, isVertical = axis == .vertical, onSetValue = onSetValue
        let box = state.wrappedValue.box
        var details = _AccessibilityDetails()
        details.role = isSecure ? .secureField : .textField
        // What is typed in a secure field is not told, only how long it is.
        details.value = isSecure ? String(repeating: "•", count: text.wrappedValue.count) : text.wrappedValue
        details.placeholder = form == .none || form == .listRow || showsLabel ? prompt : nil
        details.setValue = { new in
            state.wrappedValue.history.endCoalescing()
            text.wrappedValue = new
            select(_TextSelection(anchor: new.count, head: new.count), new)
            onSetValue?(new)
        }
        details.text = _AccessibilityText(
            text: { isSecure ? String(repeating: "•", count: text.wrappedValue.count) : text.wrappedValue },
            selection: { selected().range },
            select: { range in
                state.wrappedValue.history.endCoalescing()
                select(_TextSelection(anchor: range.lowerBound, head: range.upperBound), text.wrappedValue)
            },
            replaceSelection: { new in
                var value = text.wrappedValue
                var selection = selected()
                state.wrappedValue.history.apply(.insert(new), to: &value, selection: &selection, multiline: isVertical)
                text.wrappedValue = value
                select(selection, value)
            },
            lineStarts: { isVertical ? box.lineStarts : [0] })
        return details
    }

    private var box: some View {
        let text = text
        let state = state
        // The title is beside the box in a form.
        let prompt = form == .none || form == .listRow || showsLabel ? prompt : ""
        let isSecure = isSecure
        let box = state.wrappedValue.box
        let isVertical = axis == .vertical
        let outside = selection, onCommit = onCommit
        // Who gave the selection says where it is, and hears where it goes.
        let selected: () -> _TextSelection = {
            if let given = outside?.wrappedValue {
                let offsets = given.offsets(in: text.wrappedValue)
                let own = state.wrappedValue.selection(in: text.wrappedValue)
                return own.range == offsets.range ? own : offsets
            }
            return state.wrappedValue.selection(in: text.wrappedValue)
        }
        let select: (_TextSelection, String) -> Void = { new, value in
            state.wrappedValue.select(new, in: value)
            if let outside {
                let chosen = TextSelection(new, in: value)
                if outside.wrappedValue != chosen { outside.wrappedValue = chosen }
            }
        }
        let onSelect: (_TextSelection, Bool) -> Void = { new, isDragging in
            var new = new
            if isDragging { new.anchor = selected().anchor }
            state.wrappedValue.history.endCoalescing()
            select(new, text.wrappedValue)
        }
        let plain = style is PlainTextFieldStyle || ((form == .grouped || form == .listRow) && style is DefaultTextFieldStyle)
        let rounded = style is RoundedBorderTextFieldStyle
        let metrics = rounded ? controlSize.roundedTextFieldMetrics : controlSize.textFieldMetrics
        // The rounded border has one height for each size; the others are as high as their line and this.
        let extra: Double? = rounded ? nil : (font.map { $0._pointSize } ?? metrics.fontSize) == 9 ? 4 : 5
        let top = rounded || font == nil ? metrics.top + (isInToolbar && !rounded ? 1 : 0) : 2
        // By itself it leaves two points more than its bezel, or than its text, at each side.
        let idealMargin = plain ? 6.0 : 2
        return HStack(spacing: 0) {
            Group {
                if isVertical {
                    _EditableText(
                        text: text.wrappedValue, selection: selected(), isFocused: state.wrappedValue.isFocused,
                        box: box, revision: state.wrappedValue.revision, onSelect: onSelect,
                        onScroll: { state.wrappedValue.revision += 1 }, growsWithText: true,
                        ideal: (text.wrappedValue.isEmpty ? prompt : text.wrappedValue, idealMargin), isInBezel: !plain && !rounded)
                        .overlay(alignment: .topLeading) {
                            if text.wrappedValue.isEmpty {
                                Text(verbatim: prompt).foregroundStyle(Color(white: colorScheme == .dark ? 1 : 0, opacity: 0.25))
                                    .allowsHitTesting(false)
                            }
                        }
                        .environment(\._scrollerGutter, 0)
                } else {
                    _EditableLine(
                        text: text.wrappedValue, prompt: prompt, isSecure: isSecure, selection: selected(),
                        isFocused: state.wrappedValue.isFocused, scroll: state.wrappedValue.scroll, idealMargin: idealMargin,
                        onSelect: onSelect)
                }
            }
                .font(font ?? .system(size: metrics.fontSize))
                .transformEnvironment(\.self) { $0._dimFieldText() }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.leading, plain ? 0 : metrics.horizontalPadding)
                // A long text goes on two points over the room of the other side.
                .padding(.trailing, (plain ? 0 : metrics.horizontalPadding) - 2)
                .padding(.top, plain ? 0 : top)
                .padding(.bottom, plain ? 0 : extra.map { $0 - top } ?? (isVertical ? 3 : 0))
                .frame(height: plain || extra != nil || isVertical ? nil : metrics.height, alignment: .top)
                .background {
                    // The bezel is drawn by the platform: the sunken one of the default and square
                    // styles, the rounded one of the rounded border style. The plain style has none.
                    if !plain, isInToolbar {
                        RoundedRectangle(cornerRadius: 6).strokeBorder(_ToolbarLook(isDark: colorScheme == .dark).color(_ToolbarLook.line))
                    } else if !plain {
                        _NativeControlBezel(RenderControl(
                            rounded ? .textFieldRounded : .textField, size: controlSize.renderSize))
                            // A field of the dark appearance draws its bezel two points shorter.
                            .padding(.vertical, colorScheme == .dark ? 1 : 0)
                            .padding(.top, metrics.bezelTop)
                    }
                }
                .compositingGroup()
        }
        ._onTextInput(
            focus: { focused in
                let left = state.wrappedValue.isFocused && !focused
                state.wrappedValue.setFocus(focused)
                if left { onCommit?() }
            },
            input: { event in
                if event == .submit { onCommit?() }
                var value = text.wrappedValue
                var selection = selected()
                if isVertical, box.move(&selection, for: event) {
                    state.wrappedValue.history.endCoalescing()
                } else {
                    state.wrappedValue.history.apply(event, to: &value, selection: &selection, multiline: isVertical)
                    if value != text.wrappedValue { text.wrappedValue = value }
                }
                select(selection, value)
            },
            selection: { isSecure ? nil : selected().selected(in: text.wrappedValue) },
            selectsAll: {
                guard !text.wrappedValue.isEmpty else { return }
                state.wrappedValue.history.endCoalescing()
                select(_TextSelection(anchor: 0, head: text.wrappedValue.count), text.wrappedValue)
            })
            ._accessible(as: accessibility(selected, select))
    }
}

/// The font size of a text field, the room at each side of its text and above it, and the height of its frame.
struct _TextFieldMetrics {
    let fontSize: Double
    let horizontalPadding: Double
    let top: Double
    var height: Double
    /// The room above the bezel of the smaller fields, inside the frame.
    var bezelTop = 0.0
}

extension ControlSize {
    /// The metrics of a field with the sunken bezel, as SwiftUI sets them on the Mac.
    var textFieldMetrics: _TextFieldMetrics {
        switch self {
        case .mini: _TextFieldMetrics(fontSize: 9, horizontalPadding: 4, top: 2, height: 15, bezelTop: 2)
        case .small: _TextFieldMetrics(fontSize: 11, horizontalPadding: 4, top: 3, height: 18, bezelTop: 1)
        case .regular, .large, .extraLarge: _TextFieldMetrics(fontSize: 13, horizontalPadding: 4, top: 2, height: 21)
        }
    }

    /// The metrics of a field with the rounded border.
    var roundedTextFieldMetrics: _TextFieldMetrics {
        switch self {
        case .mini: _TextFieldMetrics(fontSize: 9, horizontalPadding: 8, top: 3, height: 17, bezelTop: 2)
        case .small: _TextFieldMetrics(fontSize: 11, horizontalPadding: 9, top: 3, height: 19, bezelTop: 1)
        case .regular: _TextFieldMetrics(fontSize: 13, horizontalPadding: 11, top: 3, height: 22)
        case .large, .extraLarge: _TextFieldMetrics(fontSize: 13, horizontalPadding: 11, top: 7, height: 30)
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
