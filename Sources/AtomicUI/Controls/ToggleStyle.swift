@_spi(Host) import AtomicCore
#if os(macOS) || os(Windows)
import AtomicRender
#endif

/// Properties of a toggle being created (`SwiftUI.ToggleStyleConfiguration`).
public struct ToggleStyleConfiguration {
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    /// A type-erased label for the toggle.
    public struct Label: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(_HideableLabel(view))
        }
    }

    /// The projected binding to whether the toggle is on.
    @Binding public var isOn: Bool

    /// A view representing the label of the toggle.
    public let label: Label

    /// Whether it stands for several values that are not the same.
    public var isMixed = false
    /// Whether the label may have more under its title.
    var hasDetail = false

    public init(isOn: Binding<Bool>, label: Label) {
        self._isOn = isOn
        self.label = label
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all toggles within a view hierarchy (`SwiftUI.ToggleStyle`).
@MainActor @preconcurrency public protocol ToggleStyle: Sendable {
    /// A view that represents the appearance of a toggle.
    associatedtype Body: View
    typealias Configuration = ToggleStyleConfiguration

    /// Creates a view that represents the body of a toggle.
    @ViewBuilder func makeBody(configuration: ToggleStyleConfiguration) -> Self.Body
}

/// The default toggle style (`SwiftUI.DefaultToggleStyle`): a checkbox on macOS, as there, and a switch elsewhere.
public struct DefaultToggleStyle: _RemoveGlobalActorIsolation, ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _DefaultToggle(configuration: configuration)
        #else
        SwitchToggleStyle().makeBody(configuration: configuration)
        #endif
    }
}

/// A toggle style that displays a switch (`SwiftUI.SwitchToggleStyle`).
public struct SwitchToggleStyle: _RemoveGlobalActorIsolation, ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _NativeSwitch(configuration: configuration)
        #else
        let isOn = configuration.$isOn
        HStack(spacing: 8) {
            configuration.label
            ZStack(alignment: isOn.wrappedValue ? .trailing : .leading) {
                _WithControlPalette { palette in
                    Capsule()
                        .fill(isOn.wrappedValue ? palette.accent : palette.emptyTrack)
                }
                    .frame(width: 38, height: 22)
                Circle()
                    .fill(Color.white)
                    .frame(width: 18, height: 18)
                    .padding(.all, 2)
            }
            .frame(width: 38, height: 22)
            ._onPress { isOn.wrappedValue.toggle() }
            ._accessibilityToggle(.switch, isOn: isOn.wrappedValue)
        }
        #endif
    }
}

/// A toggle style that displays a checkbox (`SwiftUI.CheckboxToggleStyle`).
public struct CheckboxToggleStyle: _RemoveGlobalActorIsolation, ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _NativeCheckbox(configuration: configuration)
        #else
        let isOn = configuration.$isOn
        HStack(spacing: 6) {
            ZStack {
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 3)
                        .fill(isOn.wrappedValue ? palette.accent : palette.button)
                }
                    .frame(width: 14, height: 14)
                if isOn.wrappedValue {
                    Text("✓")
                        .font(.system(size: 10, weight: .bold))
                        .foregroundColor(Color.white)
                } else {
                    _WithControlPalette { palette in
                        RoundedRectangle(cornerRadius: 3)
                            .stroke(palette.buttonBorder, lineWidth: 1)
                    }
                        .frame(width: 14, height: 14)
                }
            }
            .frame(width: 14, height: 14)
            configuration.label
        }
        // The box and the label both toggle.
        ._onPress { isOn.wrappedValue.toggle() }
        ._accessibilityToggle(.checkBox, isOn: isOn.wrappedValue)
        #endif
    }
}

#if os(macOS) || os(Windows)
/// A checkbox as the Mac draws it: the native box, then the label in the system font of the control's size. The box
/// and the label both toggle.
private struct _NativeCheckbox: _RemoveGlobalActorIsolation, View {
    let configuration: ToggleStyleConfiguration
    @Environment(\.controlSize) private var controlSize
    @Environment(\.labelsHidden) private var labelsHidden

    var body: some View {
        let isOn = configuration.$isOn
        let metrics = controlSize.checkboxMetrics
        let box: RenderControl = {
            var box = RenderControl(.checkbox, size: controlSize.renderSize, isOn: isOn.wrappedValue)
            box.isMixed = configuration.isMixed
            return box
        }()
        // On the first line of the title when there is more under it.
        HStack(alignment: configuration.hasDetail ? .firstTextBaseline : ._firstLineCenter,
               spacing: labelsHidden ? 0 : metrics.spacing) {
            _NativeControlBezel(box)
                .frame(width: metrics.box, height: metrics.box)
                // Without a label, a text beside it stands on its bottom.
                .alignmentGuide(.firstTextBaseline) { $0.height - (labelsHidden ? 0 : 2) }
                // A checkbox keeps the system accent whatever the tint, as on the Mac.
                .tint(nil)
            configuration.label._controlLabel().environment(\._listLabel, nil)
                .alignmentGuide(._firstLineCenter) { label in
                    (label.height - (label[.lastTextBaseline] - label[.firstTextBaseline])) / 2
                }
        }
        ._onPress { isOn.wrappedValue.toggle() }
        ._accessibilityLabel(from: configuration.label.environment(\.labelsHidden, false))
        ._accessibilityToggle(.checkBox, isOn: isOn.wrappedValue, isMixed: configuration.isMixed)
    }
}

extension VerticalAlignment {
    private enum FirstLineCenter: AlignmentID {
        static func defaultValue(in context: ViewDimensions) -> CGFloat { context.height / 2 }
    }

    /// The middle of the first line of a title. What is around does not see it.
    fileprivate static let _firstLineCenter = VerticalAlignment(FirstLineCenter.self)
}

/// A checkbox, or in a grouped form a small switch at the end of its row.
private struct _DefaultToggle: _RemoveGlobalActorIsolation, View {
    let configuration: ToggleStyleConfiguration
    @Environment(\._formLayout) private var form
    @Environment(\._isInToolbar) private var isInToolbar

    var body: some View {
        if isInToolbar {
            _NativeToggleButton(configuration: configuration)
        } else if form == .grouped {
            _NativeSwitch(configuration: configuration)
        } else {
            _NativeCheckbox(configuration: configuration)
        }
    }
}

/// A toggle that is a button, of the style that buttons have there.
private struct _NativeToggleButton: _RemoveGlobalActorIsolation, View {
    let configuration: ToggleStyleConfiguration

    var body: some View {
        let isOn = configuration.$isOn
        // The label is what the button shows, so hiding labels leaves it.
        Button { isOn.wrappedValue.toggle() } label: { configuration.label.environment(\.labelsHidden, false) }
            .environment(\._toggledButton, isOn.wrappedValue)
            .layoutValue(key: _IsOnInGroup.self, value: isOn.wrappedValue)
            ._accessibilityToggle(.toggle, isOn: isOn.wrappedValue)
    }
}

/// A switch as the Mac draws it: the label, then the switch, which slides and crossfades smoothly when toggled.
private struct _NativeSwitch: _RemoveGlobalActorIsolation, View {
    let configuration: ToggleStyleConfiguration
    @Environment(\._formLayout) private var form
    @Environment(\.controlSize) private var givenSize
    @Environment(\._hasControlSize) private var hasControlSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlActiveState) private var activeState
    @Environment(\.isEnabled) private var isEnabled
    @Environment(\._tint) private var tint
    @State private var isPressed = false

    var body: some View {
        let isOn = configuration.$isOn
        let on = isOn.wrappedValue
        // In a grouped form it is mini when nothing says how large controls are, and it sits a point higher.
        let isDefault = form == .grouped && !hasControlSize
        let controlSize = isDefault ? .mini : givenSize
        let size = controlSize.switchSize
        let line = isDefault ? 11 : form == .grouped && controlSize == .large ? 13 : _ControlBaseline.switch[controlSize]
        let inset = 1.0
        let knob = max(8.0, size.height - inset * 2)
        let isDark = colorScheme == .dark
        let isActive = activeState != .inactive && isEnabled
        _LabeledControl(configuration.label._bodyLabel()) {
            _WithControlPalette { palette in
                let offTrack = isDark ? Color(white: 1, opacity: 0.16) : Color(white: 0, opacity: 0.14)
                let inactiveOnTrack = isDark ? Color(white: 1, opacity: 0.24) : Color(white: 175.0 / 255.0)
                let onTrack = isActive ? palette.accent : inactiveOnTrack
                let knobWidth = isPressed ? min(size.width - inset * 2, knob + 3) : knob
                let travel = max(0, size.width - inset * 2 - knobWidth)
                ZStack(alignment: .leading) {
                    Capsule()
                        .fill(on ? onTrack : offTrack)
                        .frame(width: size.width, height: size.height)
                    if on && isActive && tint != nil {
                        Capsule()
                            .fill(Color.black.opacity(0.11))
                            .frame(width: size.width, height: size.height)
                    }
                    Capsule()
                        .strokeBorder(isDark ? Color(white: 1, opacity: 0.22) : Color(white: 0, opacity: 0.12), lineWidth: 1.0)
                        .frame(width: size.width, height: size.height)
                    Capsule()
                        .fill(isDark ? Color(white: isPressed ? 0.68 : 0.78) : Color(white: isPressed ? 0.92 : 1.0))
                        .overlay {
                            Capsule()
                                .strokeBorder(Color.black.opacity(isDark ? 0.28 : 0.14), lineWidth: 0.75)
                        }
                        .frame(width: knobWidth, height: knob)
                        .shadow(color: Color.black.opacity(0.22), radius: 1.2, x: 0, y: 0.5)
                        .padding(.horizontal, inset)
                        .offset(x: on ? travel : 0)
                }
                .opacity(isEnabled ? 1.0 : 0.45)
                .animation(.easeInOut(duration: 0.16), value: on)
                .animation(.easeInOut(duration: 0.10), value: isPressed)
            }
            .frame(width: size.width, height: size.height)
            ._controlBaseline(line)
            ._onPress(pressing: { isPressed = $0 }) { isOn.wrappedValue.toggle() }
            ._accessibilityToggle(.switch, isOn: on)
        }
    }
}

extension ControlSize {
    /// The side of a checkbox's box, the room between it and the label, and the label's font size, as on the Mac.
    var checkboxMetrics: (box: Double, spacing: Double, fontSize: Double) {
        switch self {
        case .mini: (10, 1, 9)
        case .small: (12, 4, 11)
        case .regular: (14, 5, 13)
        case .large, .extraLarge: (16, 5, 13)
        }
    }

    /// The size of a switch, as on the Mac. Its label keeps the body font at every size.
    var switchSize: (width: Double, height: Double) {
        switch self {
        case .mini: (26, 15)
        case .small: (32, 18)
        case .regular, .large, .extraLarge: (38, 22)
        }
    }
}
#endif

/// A toggle style that displays as a button (`SwiftUI.ButtonToggleStyle`).
public struct ButtonToggleStyle: _RemoveGlobalActorIsolation, ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _NativeToggleButton(configuration: configuration)
        #else
        let isOn = configuration.$isOn
        // The label is what the button shows, so hiding labels leaves it.
        configuration.label
            .environment(\.labelsHidden, false)
            .foregroundColor(isOn.wrappedValue ? Color.white : Color(red: 0, green: 0, blue: 0))
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 5)
                        .fill(isOn.wrappedValue ? palette.accent : palette.subtle)
                }
            )
            ._onPress { isOn.wrappedValue.toggle() }
            ._accessibilityToggle(.toggle, isOn: isOn.wrappedValue)
        #endif
    }
}

struct ToggleStyleKey: EnvironmentKey {
    static let defaultValue: any ToggleStyle = DefaultToggleStyle()
}

extension EnvironmentValues {
    var toggleStyle: any ToggleStyle {
        get { self[ToggleStyleKey.self] }
        set { self[ToggleStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the style for toggles within this view hierarchy.
    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View {
        environment(\.toggleStyle, style)
    }
}

/// Colors the text and symbols inside with the tint, or the system blue.
struct _AccentForeground: _RemoveGlobalActorIsolation, ViewModifier {
    func body(content: Content) -> some View {
        _WithControlPalette { palette in content.foregroundColor(palette.accent) }
    }
}

nonisolated extension View {
    func _accentForeground() -> some View { modifier(_AccentForeground()) }
}

nonisolated extension ToggleStyle where Self == DefaultToggleStyle {
    /// The default toggle style (`SwiftUI.ToggleStyle.automatic`).
    public static var automatic: DefaultToggleStyle { DefaultToggleStyle() }
}

nonisolated extension ToggleStyle where Self == SwitchToggleStyle {
    /// A toggle drawn as a switch (`SwiftUI.ToggleStyle.switch`).
    public static var `switch`: SwitchToggleStyle { SwitchToggleStyle() }
}

nonisolated extension ToggleStyle where Self == CheckboxToggleStyle {
    /// A toggle drawn as a box to tick (`SwiftUI.ToggleStyle.checkbox`).
    public static var checkbox: CheckboxToggleStyle { CheckboxToggleStyle() }
}

nonisolated extension ToggleStyle where Self == ButtonToggleStyle {
    /// A toggle drawn as a button (`SwiftUI.ToggleStyle.button`).
    public static var button: ButtonToggleStyle { ButtonToggleStyle() }
}
