@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
import AtomicRender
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
struct _LineEditor<Label: View>: View {
    let label: Label
    var showsLabel = true
    let text: Binding<String>
    let prompt: String
    let isSecure: Bool
    let state: Binding<_LineEditorState>
    @Environment(\.textFieldStyle) private var style
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.font) private var font

    var body: some View {
        let text = text
        let state = state
        let isSecure = isSecure
        let plain = style is PlainTextFieldStyle
        let rounded = style is RoundedBorderTextFieldStyle
        let metrics = controlSize.textFieldMetrics(inDark: colorScheme == .dark)
        // The rounded border style draws a point taller than the sunken bezel.
        let height = metrics.height + (rounded ? 1 : 0)
        let bezel = metrics.bezelHeight + (rounded ? 1 : 0)
        return HStack(spacing: 8) {
            #if os(macOS)
            // The label of a field is only read by accessibility on the Mac: the title without a prompt is
            // the placeholder of the empty box.
            #else
            if showsLabel { label }
            #endif
            _EditableLine(
                text: text.wrappedValue, prompt: prompt, isSecure: isSecure,
                selection: state.wrappedValue.selection(in: text.wrappedValue),
                isFocused: state.wrappedValue.isFocused, scroll: state.wrappedValue.scroll,
                onSelect: { new, isDragging in
                    var new = new
                    if isDragging {
                        new.anchor = state.wrappedValue.selection(in: text.wrappedValue).anchor
                    }
                    state.wrappedValue.history.endCoalescing()
                    state.wrappedValue.select(new, in: text.wrappedValue)
                })
                .font(font ?? .system(size: metrics.fontSize))
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(.horizontal, plain ? 0 : rounded ? 11 : metrics.horizontalPadding)
                .frame(minHeight: plain ? 0 : height)
                .background {
                    // The bezel is drawn by the platform: the sunken one of the default and square
                    // styles, the rounded one of the rounded border style. The plain style has none.
                    // A mini or small field keeps room above its bezel, which sits at the bottom.
                    if !plain {
                        _NativeControlBezel(RenderControl(
                            rounded ? .textFieldRounded : .textField, size: controlSize.renderSize))
                            .frame(height: bezel)
                            .offset(y: height - bezel)
                    }
                }
        }
        ._onTextInput(
            focus: { state.wrappedValue.setFocus($0) },
            input: { event in
                var value = text.wrappedValue
                var selection = state.wrappedValue.selection(in: value)
                state.wrappedValue.history.apply(event, to: &value, selection: &selection)
                if value != text.wrappedValue { text.wrappedValue = value }
                state.wrappedValue.select(selection, in: value)
            },
            selection: {
                isSecure ? nil : state.wrappedValue.selection(in: text.wrappedValue).selected(in: text.wrappedValue)
            },
            selectsAll: {
                guard !text.wrappedValue.isEmpty else { return }
                state.wrappedValue.history.endCoalescing()
                state.wrappedValue.select(_TextSelection(anchor: 0, head: text.wrappedValue.count),
                                          in: text.wrappedValue)
            })
    }
}

extension ControlSize {
    /// The font size, the room at each side of the text, the height of a field's frame and the height of its
    /// bezel, as SwiftUI sets them on the Mac; a mini or small field keeps room above its bezel, and a field
    /// of the dark appearance draws two points shorter.
    func textFieldMetrics(inDark dark: Bool)
        -> (fontSize: Double, horizontalPadding: Double, height: Double, bezelHeight: Double) {
        switch self {
        case .mini: (9, 4, dark ? 13 : 15, dark ? 11 : 13)
        case .small: (11, 4, dark ? 16 : 18, dark ? 15 : 17)
        case .regular: (13, 4, dark ? 19 : 21, dark ? 19 : 21)
        case .large, .extraLarge: (13, 4, dark ? 19 : 21, dark ? 19 : 21)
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
