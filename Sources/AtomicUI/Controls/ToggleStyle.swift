import AtomicCore

/// Properties of a toggle being created (`SwiftUI.ToggleStyleConfiguration`).
public struct ToggleStyleConfiguration {
    /// A type-erased label for the toggle.
    public struct Label: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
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

/// The default toggle style (`SwiftUI.DefaultToggleStyle`).
public struct DefaultToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        SwitchToggleStyle().makeBody(configuration: configuration)
    }
}

/// A toggle style that displays a switch (`SwiftUI.SwitchToggleStyle`).
public struct SwitchToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        HStack(spacing: 8) {
            configuration.label
            Spacer()
            Button(action: {
                let binding = configuration.$isOn
                binding.wrappedValue.toggle()
            }) {
                HStack(spacing: 0) {
                    if configuration.isOn {
                        Spacer()
                    }
                    Circle()
                        .fill(Color.white)
                        .frame(width: 20, height: 20)
                        .padding(.all, 2)
                    if !configuration.isOn {
                        Spacer()
                    }
                }
                .frame(width: 44, height: 24)
                .background(
                    Capsule()
                        .fill(configuration.isOn ? Color(red: 0.20, green: 0.78, blue: 0.35) : Color(white: 0.82))
                )
            }
            .buttonStyle(.plain)
        }
    }
}

/// A toggle style that displays a checkbox (`SwiftUI.CheckboxToggleStyle`).
public struct CheckboxToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        HStack(spacing: 6) {
            Button(action: {
                let binding = configuration.$isOn
                binding.wrappedValue.toggle()
            }) {
                Text(configuration.isOn ? "[✓]" : "[ ]")
            }
            configuration.label
        }
    }
}

/// A toggle style that displays as a button (`SwiftUI.ButtonToggleStyle`).
public struct ButtonToggleStyle: ToggleStyle {
    public init() {}

    public func makeBody(configuration: ToggleStyleConfiguration) -> some View {
        Button(action: {
            let binding = configuration.$isOn
            binding.wrappedValue.toggle()
        }) {
            configuration.label
                .opacity(configuration.isOn ? 1.0 : 0.6)
        }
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
