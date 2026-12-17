import AtomicCore

/// Properties of a toggle being created (`SwiftUI.ToggleStyleConfiguration`).
public struct ToggleStyleConfiguration {
    /// A type-erased label for the toggle.
    public struct Label: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(_HideableLabel(view))
        }
    }

    /// The projected binding to whether the toggle is on.
    @Binding public var isOn: Bool

    /// A view representing the label of the toggle.
    public let label: Label

    public init(isOn: Binding<Bool>, label: Label) {
        self._isOn = isOn
        self.label = label
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all toggles within a view hierarchy (`SwiftUI.ToggleStyle`).
public protocol ToggleStyle: Sendable {
    /// A view that represents the appearance of a toggle.
    associatedtype Body: View

    /// Creates a view that represents the body of a toggle.
    @ViewBuilder func makeBody(configuration: ToggleStyleConfiguration) -> Self.Body
}

/// The default toggle style (`SwiftUI.DefaultToggleStyle`): a checkbox on macOS, as there, and a switch elsewhere.
public struct DefaultToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        #if os(macOS)
        CheckboxToggleStyle().makeBody(configuration: configuration)
        #else
        SwitchToggleStyle().makeBody(configuration: configuration)
        #endif
    }
}

/// A toggle style that displays a switch (`SwiftUI.SwitchToggleStyle`).
public struct SwitchToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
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
        }
    }
}

/// A toggle style that displays a checkbox (`SwiftUI.CheckboxToggleStyle`).
public struct CheckboxToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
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
    }
}

/// A toggle style that displays as a button (`SwiftUI.ButtonToggleStyle`).
public struct ButtonToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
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

extension View {
    /// Sets the style for toggles within this view hierarchy.
    public func toggleStyle<S: ToggleStyle>(_ style: S) -> some View {
        environment(\.toggleStyle, style)
    }
}

/// Colors the text and symbols inside with the tint, or the system blue.
struct _AccentForeground: ViewModifier {
    func body(content: Content) -> some View {
        _WithControlPalette { palette in content.foregroundColor(palette.accent) }
    }
}

extension View {
    func _accentForeground() -> some View { modifier(_AccentForeground()) }
}

extension ToggleStyle where Self == SwitchToggleStyle {
    /// A toggle drawn as a switch (`SwiftUI.ToggleStyle.switch`).
    public static var `switch`: SwitchToggleStyle { SwitchToggleStyle() }
}

extension ToggleStyle where Self == CheckboxToggleStyle {
    /// A toggle drawn as a box to tick (`SwiftUI.ToggleStyle.checkbox`).
    public static var checkbox: CheckboxToggleStyle { CheckboxToggleStyle() }
}
