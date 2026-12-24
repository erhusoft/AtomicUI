import AtomicCore

/// A type that applies standard interaction behavior and a custom appearance to all text fields within a view hierarchy (`SwiftUI.TextFieldStyle`).
public protocol TextFieldStyle: Sendable {
    associatedtype _Body: View = Never
    typealias _Label = _TextFieldStyleLabel

    @ViewBuilder
    func _body(configuration: TextField<Self._Label>) -> Self._Body
}

extension TextFieldStyle where Self._Body == Never {
    public func _body(configuration: TextField<Self._Label>) -> Never {
        fatalError("Primitive TextFieldStyle._body cannot be evaluated directly")
    }
}

/// The default text field style (`SwiftUI.DefaultTextFieldStyle`).
public struct DefaultTextFieldStyle: TextFieldStyle {
    public init() {}
}

/// A text field style with no adornment (`SwiftUI.PlainTextFieldStyle`).
public struct PlainTextFieldStyle: TextFieldStyle {
    public init() {}
}

/// A text field style that displays a rounded border (`SwiftUI.RoundedBorderTextFieldStyle`).
public struct RoundedBorderTextFieldStyle: TextFieldStyle {
    public init() {}
}

/// A text field style that displays a square border (`SwiftUI.SquareBorderTextFieldStyle`).
public struct SquareBorderTextFieldStyle: TextFieldStyle {
    public init() {}
}

extension TextFieldStyle where Self == DefaultTextFieldStyle {
    public static var automatic: DefaultTextFieldStyle { DefaultTextFieldStyle() }
}

extension TextFieldStyle where Self == PlainTextFieldStyle {
    public static var plain: PlainTextFieldStyle { PlainTextFieldStyle() }
}

extension TextFieldStyle where Self == RoundedBorderTextFieldStyle {
    public static var roundedBorder: RoundedBorderTextFieldStyle { RoundedBorderTextFieldStyle() }
}

extension TextFieldStyle where Self == SquareBorderTextFieldStyle {
    public static var squareBorder: SquareBorderTextFieldStyle { SquareBorderTextFieldStyle() }
}

struct TextFieldStyleKey: EnvironmentKey {
    static let defaultValue: any TextFieldStyle = DefaultTextFieldStyle()
}

extension EnvironmentValues {
    var textFieldStyle: any TextFieldStyle {
        get { self[TextFieldStyleKey.self] }
        set { self[TextFieldStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the style for text fields within this view hierarchy.
    public func textFieldStyle<S: TextFieldStyle>(_ style: S) -> some View {
        environment(\.textFieldStyle, style)
    }
}
