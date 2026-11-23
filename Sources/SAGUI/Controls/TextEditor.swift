import SAGCore

/// A view that can display and edit longform text (`SwiftUI.TextEditor`).
public struct TextEditor: View {
    public typealias Body = Text

    @Binding public var text: String

    public init(text: Binding<String>) {
        self._text = text
    }

    public var body: Text {
        Text(text)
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
