@_spi(Host) import AtomicCore
import AtomicRender

/// Properties of a button being created (`SwiftUI.ButtonStyleConfiguration`).
public struct ButtonStyleConfiguration {
    /// A type-erased label for the button.
    public struct Label: _RemoveGlobalActorIsolation, View {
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
@MainActor @preconcurrency public protocol ButtonStyle: Sendable {
    /// A view that represents the appearance of a button.
    associatedtype Body: View
    typealias Configuration = ButtonStyleConfiguration

    /// Creates a view that represents the body of a button.
    @ViewBuilder func makeBody(configuration: ButtonStyleConfiguration) -> Self.Body
}

/// A style of the system, that draws the button as it looks and leaves to it when it answers.
public protocol _SystemButtonStyle: _RemoveGlobalActorIsolation, PrimitiveButtonStyle {
    associatedtype Look: View

    @ViewBuilder func _look(_ configuration: ButtonStyleConfiguration) -> Look
}

extension _SystemButtonStyle {
    public func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> some View {
        Button(configuration).buttonStyle(self)
    }

    var _asButtonStyle: any ButtonStyle {
        self is PlainButtonStyle ? _SystemLook(style: self) : _FramedSystemLook(style: self)
    }
}

/// What a style of the system draws, for a button to use it as one of the app.
private struct _SystemLook<Style: _SystemButtonStyle>: _RemoveGlobalActorIsolation, ButtonStyle, _LookOfSystem {
    let style: Style
    var system: any _SystemButtonStyle { style }

    func makeBody(configuration: ButtonStyleConfiguration) -> some View { style._look(configuration) }
}

/// The look of a button that a style of the system draws.
protocol _LookOfSystem {
    var system: any _SystemButtonStyle { get }
}

/// The look of a button that is pressed anywhere in its frame.
protocol _FramedLook {}

private struct _FramedSystemLook<Style: _SystemButtonStyle>: _RemoveGlobalActorIsolation, ButtonStyle, _FramedLook, _LookOfSystem {
    let style: Style
    var system: any _SystemButtonStyle { style }

    func makeBody(configuration: ButtonStyleConfiguration) -> some View { style._look(configuration) }
}

/// The default button style.
public struct DefaultButtonStyle: _SystemButtonStyle {
    public init() {}

    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        BorderedButtonStyle()._look(configuration)
    }
}

/// A button style that applies a border (`SwiftUI.BorderedButtonStyle`).
public struct BorderedButtonStyle: _SystemButtonStyle {
    public init() {}

    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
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
public struct BorderlessButtonStyle: _SystemButtonStyle {
    public init() {}

    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        // On the Mac its label is secondary text, whatever the role.
        _BorderlessButton(configuration: configuration)
        #else
        configuration._labelShowingRole
            .opacity(configuration.isPressed ? 0.6 : 1.0)
        #endif
    }
}

/// What a button without a bezel shows, all of it by half when the button is disabled.
struct _DimmingLabel<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: Content
    var opacity = 1.0
    @Environment(\.isEnabled) private var isEnabled

    var body: some View { content.opacity(isEnabled ? opacity : 0.5) }
}

/// A button style that doesn't style or decorate its content (`SwiftUI.PlainButtonStyle`).
public struct PlainButtonStyle: _SystemButtonStyle {
    public init() {}

    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        _DimmingLabel(content: configuration.label, opacity: configuration.isPressed ? 0.8 : 1)
    }
}

/// A button style that fills the button with a prominent tint color (`SwiftUI.BorderedProminentButtonStyle`).
public struct BorderedProminentButtonStyle: _SystemButtonStyle {
    public init() {}

    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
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

#if os(macOS) || os(Windows)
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
struct _PushButton: _RemoveGlobalActorIsolation, View {
    let configuration: ButtonStyleConfiguration
    let isProminent: Bool
    /// Whether it stands for a toggle that is on.
    @Environment(\._toggledButton) private var toggled
    @Environment(\._isInToolbar) private var isInToolbar
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\.controlSize) private var controlSize
    @Environment(\.controlActiveState) private var activeState
    @Environment(\._inControlGroup) private var inControlGroup
    @Environment(\._buttonBorderShape) private var border
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        if isInToolbar {
            _ToolbarControlLabel(isOn: toggled ?? isProminent, isPressed: configuration.isPressed) { configuration.label }
        } else {
            button
        }
    }

    @ViewBuilder private var button: some View {
        let metrics = controlSize.pushButtonMetrics
        // The accent color shows only in the key window; elsewhere the button looks like any other. A destructive
        // role does not color a push button's label on the Mac.
        let isKey = activeState == .key, isOn = toggled == true
        let isProminent = isProminent && isKey && toggled != false
        // AppKit centers the title of a button in a frame with whole points.
        let label = configuration.label._orStandIn().multilineTextAlignment(.center)._controlLabel().foregroundColor(!isEnabled ? nil
            : isKey && (isProminent || isOn) ? Color(white: 1, opacity: colorScheme == .dark || configuration.isPressed ? 0.85 : 1)
            : isOn && colorScheme == .dark ? Color(white: self.isProminent ? 1 : 0, opacity: self.isProminent ? 0.85 : 0.75) : nil)
        if inControlGroup {
            _GroupedLabel(isPressed: configuration.isPressed, isOn: isOn) { label }
        } else if border == .circle {
            // As wide as it is high, whatever is in it.
            label
                .lineLimit(1)
                .frame(width: metrics.height - 6, height: metrics.height - 6)
                .padding(3)
                .background(_NativeControlBezel(RenderControl(
                    .circularButton, size: controlSize.renderSize, isOn: isOn, isPressed: configuration.isPressed,
                    isProminent: isProminent)))
                .compositingGroup()
                // AppKit's button does not tell where its text is.
                ._controlBaseline(3)
                ._standardSpacing()
        } else {
            label
                .modifier(_PushButtonLabelLayout(
                    height: metrics.height,
                    padding: CGSize(width: metrics.horizontalPadding, height: metrics.verticalPadding),
                    baseline: _ControlBaseline.pushButton[controlSize],
                    tallPadding: min(metrics.horizontalPadding, controlSize == .small ? 6 : 5),
                    tallHeight: metrics.tallHeight))
                .background(_NativeControlBezel(RenderControl(
                    .pushButton, size: controlSize.renderSize, isOn: isOn, isPressed: configuration.isPressed,
                    isProminent: isProminent)))
                .compositingGroup()
                ._standardSpacing()
        }
    }
}

extension ControlSize {
    /// The font size, the room on each side of the label and above and below it, the least height of a push button, that
    /// of one whose text does not fit in it, and how far its label sits from the middle, as SwiftUI sets them on the Mac.
    var pushButtonMetrics: (fontSize: Double, horizontalPadding: Double, verticalPadding: Double, height: Double,
                            tallHeight: Double, labelOffset: Double) {
        switch self {
        case .mini: (9, 5, 1, 13, 0, -1)
        case .small: (11, 6, 1, 16, 17, 0)
        case .regular: (13, 8, 1, 20, 22, -1)
        case .large, .extraLarge: (13, 8, 2, 28, 31, -1)
        }
    }
}

extension ControlSize {
    /// The room at the sides of the label of a button in a group, how the bezel around them is set, how far in from the
    /// sides and how far down, and how high the lines between them are.
    var groupedButtonMetrics: (padding: Double, bezelInset: Double, bezelOffset: Double, lineHeight: Double) {
        switch self {
        case .mini: (3, 4, -1, 7)
        case .small: (4, 1, 1, 10)
        case .regular: (5, 0, -1, 12)
        case .large, .extraLarge: (8, 2, 0, 16)
        }
    }
}
#endif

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

private struct _PaddedButtonLabel<Label: View>: _RemoveGlobalActorIsolation, View {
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

nonisolated extension PrimitiveButtonStyle where Self == DefaultButtonStyle {
    /// The style of where the button is.
    public static var automatic: DefaultButtonStyle { DefaultButtonStyle() }
}

nonisolated extension PrimitiveButtonStyle where Self == BorderedButtonStyle {
    /// A button style that applies a border.
    public static var bordered: BorderedButtonStyle {
        BorderedButtonStyle()
    }
}

nonisolated extension PrimitiveButtonStyle where Self == BorderlessButtonStyle {
    /// A button style that applies no border.
    public static var borderless: BorderlessButtonStyle {
        BorderlessButtonStyle()
    }
}

nonisolated extension PrimitiveButtonStyle where Self == PlainButtonStyle {
    /// A button style that applies no decoration.
    public static var plain: PlainButtonStyle {
        PlainButtonStyle()
    }
}

nonisolated extension PrimitiveButtonStyle where Self == BorderedProminentButtonStyle {
    /// A button style that fills the button with a prominent tint color.
    public static var borderedProminent: BorderedProminentButtonStyle {
        BorderedProminentButtonStyle()
    }
}

struct ButtonStyleKey: EnvironmentKey {
    static let defaultValue: any ButtonStyle = DefaultButtonStyle()._asButtonStyle
}

extension EnvironmentValues {
    var buttonStyle: any ButtonStyle {
        get { self[ButtonStyleKey.self] }
        set { self[ButtonStyleKey.self] = newValue }
    }
}

nonisolated extension View {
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

struct _DialogButtonRoleKey: EnvironmentKey {
    static let defaultValue = _DialogButtonContext()
}

struct _DialogButtonContext: Sendable, Equatable {
    var isFirst = false
    var isStacked = false
    var hasDestructive = false
}

extension EnvironmentValues {
    var _dialogButtonContext: _DialogButtonContext {
        get { self[ _DialogButtonRoleKey.self ] }
        set { self[ _DialogButtonRoleKey.self ] = newValue }
    }
}

/// The choices of a dialog or alert: macOS NSAlert-style rounded button pills.
/// The default choice uses the prominent accent fill with white text; destructive actions use red text on a subtle
/// fill; secondary and cancel actions use primary text on a subtle fill.
struct _DialogButtonStyle: _RemoveGlobalActorIsolation, ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        _DialogButtonBody(configuration: configuration)
    }
}

private struct _DialogButtonBody: _RemoveGlobalActorIsolation, View {
    let configuration: ButtonStyleConfiguration
    @Environment(\._dialogButtonContext) private var context

    var body: some View {
        let isDestructive = configuration.role == .destructive
        let isCancel = configuration.role == .cancel
        let isProminent = !isDestructive && (context.hasDestructive ? (!context.isStacked && isCancel) : context.isFirst)
        return _WithControlPalette { palette in
            let fill = isProminent
                ? (configuration.isPressed ? palette.accent.opacity(0.82) : palette.accent)
                : (configuration.isPressed ? palette.pressedButton : palette.subtle)
            let foreground: Color = isProminent
                ? .white
                : (isDestructive ? palette.destructive : .primary)
            configuration.label
                .font(.system(size: 13, weight: isProminent || isDestructive ? .medium : .regular))
                .foregroundColor(foreground)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(
                    RoundedRectangle(cornerRadius: 6)
                        .fill(fill)
                )
        }
        .padding(.top, context.isStacked && isCancel ? 6 : 0)
        .opacity(configuration.isPressed ? 0.9 : 1.0)
    }
}

private struct ControlHoverHighlight: _RemoveGlobalActorIsolation, ViewModifier {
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

nonisolated extension View {
    func _controlHoverHighlight() -> some View {
        modifier(ControlHoverHighlight())
    }
}
