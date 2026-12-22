@_spi(Host) import AtomicCore
import AtomicRender

/// Properties of a button being created (`SwiftUI.ButtonStyleConfiguration`).
public struct ButtonStyleConfiguration {
    /// A type-erased label for the button.
    public struct Label: View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// Whether the button is currently pressed.
    public let isPressed: Bool

    /// A view representing the label of the button.
    public let label: Label

    /// What the button is for, when it was said.
    public let role: ButtonRole?

    public init(isPressed: Bool, label: Label, role: ButtonRole? = nil) {
        self.role = role
        self.isPressed = isPressed
        self.label = label
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all buttons within a view hierarchy (`SwiftUI.ButtonStyle`).
public protocol ButtonStyle: Sendable {
    /// A view that represents the appearance of a button.
    associatedtype Body: View
    typealias Configuration = ButtonStyleConfiguration

    /// Creates a view that represents the body of a button.
    @ViewBuilder func makeBody(configuration: ButtonStyleConfiguration) -> Self.Body
}

/// The default button style.
public struct DefaultButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        BorderedButtonStyle().makeBody(configuration: configuration)
    }
}

/// A button style that applies a border (`SwiftUI.BorderedButtonStyle`).
public struct BorderedButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS)
        _PushButton(configuration: configuration, isProminent: false)
        #else
        _PaddedButtonLabel { configuration._labelShowingRole }
            .background(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 5)
                        .fill(configuration.isPressed ? palette.pressedButton : palette.button)
                }
            )
            .overlay(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 5)
                        .stroke(palette.buttonBorder, lineWidth: 1)
                }
            )
            .opacity(configuration.isPressed ? 0.8 : 1.0)
        #endif
    }
}

/// A button style that applies no border (`SwiftUI.BorderlessButtonStyle`).
public struct BorderlessButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS)
        // On the Mac its label is secondary text, whatever the role.
        configuration.label
            ._controlFont()
            ._standardSpacing()
            .foregroundStyle(.secondary)
            .opacity(configuration.isPressed ? 0.6 : 1.0)
        #else
        configuration._labelShowingRole
            .opacity(configuration.isPressed ? 0.6 : 1.0)
        #endif
    }
}

/// A button style that doesn't style or decorate its content (`SwiftUI.PlainButtonStyle`).
public struct PlainButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            ._controlFont()
            .opacity(configuration.isPressed ? 0.8 : 1.0)
    }
}

/// A button style that fills the button with a prominent tint color (`SwiftUI.BorderedProminentButtonStyle`).
public struct BorderedProminentButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS)
        _PushButton(configuration: configuration, isProminent: true)
        #else
        _PaddedButtonLabel { configuration.label.foregroundColor(Color.white) }
            .background(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 5)
                        .fill(configuration.role == .destructive ? palette.destructive : Color(red: 0.0, green: 0.48, blue: 1.0))
                        .opacity(configuration.isPressed ? 0.8 : 1.0)
                }
            )
            .opacity(configuration.isPressed ? 0.85 : 1.0)
        #endif
    }
}

#if os(macOS)
private struct InControlGroupKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var _inControlGroup: Bool {
        get { self[InControlGroupKey.self] }
        set { self[InControlGroupKey.self] = newValue }
    }
}

/// A push button as the Mac draws it: the label in the system font of the control's size, with room around it, on the
/// native bezel. Inside a `ControlGroup`, the group draws one unified bezel around all buttons.
struct _PushButton: View {
    let configuration: ButtonStyleConfiguration
    let isProminent: Bool
    @Environment(\.controlSize) private var controlSize
    @Environment(\.font) private var font
    @Environment(\.controlActiveState) private var activeState
    @Environment(\._inControlGroup) private var inControlGroup

    var body: some View {
        let metrics = controlSize.pushButtonMetrics
        // The accent color shows only in the key window; elsewhere the button looks like any other. A destructive
        // role does not color a push button's label on the Mac.
        let isProminent = isProminent && activeState == .key
        let label = isProminent
            ? AnyView(configuration.label.foregroundColor(Color.white))
            : AnyView(configuration.label)
        if inControlGroup {
            label
                .font(font ?? .system(size: metrics.fontSize))
                .offset(y: metrics.labelOffset)
                .padding(.horizontal, metrics.horizontalPadding)
                .padding(.vertical, metrics.verticalPadding)
                .frame(maxWidth: .infinity, minHeight: metrics.height)
                .opacity(configuration.isPressed ? 0.6 : 1.0)
        } else {
            label
                .font(font ?? .system(size: metrics.fontSize))
                .offset(y: metrics.labelOffset)
                .padding(.horizontal, metrics.horizontalPadding)
                .padding(.vertical, metrics.verticalPadding)
                .frame(minHeight: metrics.height)
                .background(_NativeControlBezel(RenderControl(
                    .pushButton, size: controlSize.renderSize, isPressed: configuration.isPressed,
                    isProminent: isProminent)))
        }
    }
}

extension ControlSize {
    /// The font size, the room on each side of the label and above and below it, the least height of a push button and
    /// how far its label sits from the middle, as SwiftUI sets them on the Mac.
    var pushButtonMetrics: (fontSize: Double, horizontalPadding: Double, verticalPadding: Double, height: Double,
                            labelOffset: Double) {
        switch self {
        case .mini: (9, 5, 1, 13, -1)
        case .small: (11, 6, 1, 16, 0)
        case .regular: (13, 8, 1, 20, -1)
        case .large, .extraLarge: (13, 8, 2, 28, -1)
        }
    }
}
#endif

/// The font of the texts of a control that has none of its own, which follows the size of the control on the Mac.
private struct _ControlFont: ViewModifier {
    @Environment(\.controlSize) private var controlSize
    @Environment(\.font) private var font

    func body(content: Content) -> some View {
        content.font(font ?? controlSize.controlFont)
    }
}

extension ControlSize {
    /// The font of the texts of a control of this size; `nil` is the default one.
    var controlFont: Font? {
        #if os(macOS)
        switch self {
        case .mini: .system(size: 9)
        case .small: .system(size: 11)
        case .regular, .large, .extraLarge: nil
        }
        #else
        nil
        #endif
    }
}

extension View {
    /// Shows the texts inside in the font of the control's size, unless one was set.
    func _controlFont() -> some View { modifier(_ControlFont()) }
}

extension ControlSize {
    var renderSize: RenderControl.Size {
        switch self {
        case .mini: .mini
        case .small: .small
        case .regular: .regular
        case .large, .extraLarge: .large
        }
    }
}

private struct _PaddedButtonLabel<Label: View>: View {
    @Environment(\.controlSize) private var controlSize
    @ViewBuilder let label: () -> Label

    var body: some View {
        let padding = controlSize.controlPadding
        label()
            .padding(.horizontal, padding.horizontal)
            .padding(.vertical, padding.vertical)
    }
}

extension ControlSize {
    var controlPadding: (horizontal: Double, vertical: Double) {
        switch self {
        case .mini: (5, 1)
        case .small: (8, 2)
        case .regular: (10, 4)
        case .large: (14, 7)
        case .extraLarge: (18, 10)
        }
    }
}

extension ButtonStyle where Self == BorderedButtonStyle {
    /// A button style that applies a border.
    public static var bordered: BorderedButtonStyle {
        BorderedButtonStyle()
    }
}

extension ButtonStyle where Self == BorderlessButtonStyle {
    /// A button style that applies no border.
    public static var borderless: BorderlessButtonStyle {
        BorderlessButtonStyle()
    }
}

extension ButtonStyle where Self == PlainButtonStyle {
    /// A button style that applies no decoration.
    public static var plain: PlainButtonStyle {
        PlainButtonStyle()
    }
}

extension ButtonStyle where Self == BorderedProminentButtonStyle {
    /// A button style that fills the button with a prominent tint color.
    public static var borderedProminent: BorderedProminentButtonStyle {
        BorderedProminentButtonStyle()
    }
}

struct ButtonStyleKey: EnvironmentKey {
    static let defaultValue: any ButtonStyle = DefaultButtonStyle()
}

extension EnvironmentValues {
    var buttonStyle: any ButtonStyle {
        get { self[ButtonStyleKey.self] }
        set { self[ButtonStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for buttons within this view hierarchy.
    public func buttonStyle<S: ButtonStyle>(_ style: S) -> some View {
        // A primitive style set further out no longer applies.
        environment(\.buttonStyle, style)
            .environment(\.primitiveButtonStyle, nil)
    }
}

extension ButtonStyleConfiguration {
    /// The label, in red when the button destroys something.
    @ViewBuilder var _labelShowingRole: some View {
        if role == .destructive {
            _WithControlPalette { palette in
                label.foregroundColor(palette.destructive)
            }
        } else {
            label
        }
    }
}

/// The choices of a dialog or alert: macOS-style rounded button pills preserving role colors.
struct _DialogButtonStyle: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        _WithControlPalette { palette in
            configuration._labelShowingRole
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(configuration.isPressed ? palette.pressedButton : palette.subtle)
                )
        }
        .opacity(configuration.isPressed ? 0.85 : 1.0)
    }
}

private struct ControlHoverHighlight: ViewModifier {
    @Environment(\.isEnabled) private var enabled
    @Environment(\.colorScheme) private var scheme
    @State private var hovered = false

    func body(content: Content) -> some View {
        content.background {
            if enabled && hovered {
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color(white: scheme == .dark ? 1 : 0, opacity: 0.07))
            }
        }
        .onHover { hovered = $0 }
    }
}

extension View {
    func _controlHoverHighlight() -> some View {
        modifier(ControlHoverHighlight())
    }
}
