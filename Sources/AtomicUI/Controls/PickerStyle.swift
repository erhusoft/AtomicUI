import AtomicCore

/// Properties of a picker being created (`SwiftUI.PickerStyleConfiguration`).
public struct PickerStyleConfiguration {
    /// A type-erased label for the picker.
    public struct Label: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A type-erased content view for the picker options.
    public struct Content: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// The label of the picker.
    public let label: Label

    /// The options content of the picker.
    public let content: Content

    /// A human-readable description or title of the currently selected value.
    public let selectedTitle: String

    public init(
        label: Label,
        content: Content,
        selectedTitle: String = ""
    ) {
        self.label = label
        self.content = content
        self.selectedTitle = selectedTitle
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all pickers within a view hierarchy (`SwiftUI.PickerStyle`).
public protocol PickerStyle: Sendable {
    /// A view that represents the appearance of a picker.
    associatedtype Body: View = AnyView

    /// Creates a view that represents the body of a picker.
    @ViewBuilder func makeBody(configuration: PickerStyleConfiguration) -> Self.Body
}

extension PickerStyle where Body == AnyView {
    public func makeBody(configuration: PickerStyleConfiguration) -> AnyView {
        AnyView(
            HStack(spacing: 8) {
                configuration.label
                configuration.content
            }
        )
    }
}

/// The default picker style (`SwiftUI.DefaultPickerStyle`).
public struct DefaultPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        MenuPickerStyle().makeBody(configuration: configuration)
    }
}

/// A picker style that presents the options as a menu (`SwiftUI.MenuPickerStyle`).
public struct MenuPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        HStack(spacing: 8) {
            configuration.label
            HStack(spacing: 4) {
                Text(configuration.selectedTitle.isEmpty ? "Select" : configuration.selectedTitle)
                    .font(.body)
                Text("⌵")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundColor(Color(white: 0.4))
            }
            .padding(.horizontal, 8)
            .padding(.vertical, 4)
            .background(
                RoundedRectangle(cornerRadius: 5)
                    .fill(Color(white: 0.94))
            )
            .overlay(
                RoundedRectangle(cornerRadius: 5)
                    .stroke(Color(white: 0.78), lineWidth: 1)
            )
        }
    }
}

/// A picker style that presents options as a horizontal segmented control (`SwiftUI.SegmentedPickerStyle`).
public struct SegmentedPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            configuration.label
            HStack(spacing: 2) {
                configuration.content
            }
            .padding(2)
            .background(
                RoundedRectangle(cornerRadius: 6)
                    .fill(Color(white: 0.90))
            )
        }
    }
}

/// A picker style that presents options as a radio button group (`SwiftUI.RadioGroupPickerStyle`).
public struct RadioGroupPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            configuration.label
            configuration.content
        }
    }
}

/// A picker style that displays options inline with neighboring content (`SwiftUI.InlinePickerStyle`).
public struct InlinePickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        HStack(spacing: 8) {
            configuration.label
            configuration.content
        }
    }
}

extension PickerStyle where Self == DefaultPickerStyle {
    public static var automatic: DefaultPickerStyle { DefaultPickerStyle() }
}

extension PickerStyle where Self == MenuPickerStyle {
    public static var menu: MenuPickerStyle { MenuPickerStyle() }
}

extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { SegmentedPickerStyle() }
}

extension PickerStyle where Self == RadioGroupPickerStyle {
    public static var radioGroup: RadioGroupPickerStyle { RadioGroupPickerStyle() }
}

extension PickerStyle where Self == InlinePickerStyle {
    public static var inline: InlinePickerStyle { InlinePickerStyle() }
}

struct PickerStyleKey: EnvironmentKey {
    static let defaultValue: any PickerStyle = DefaultPickerStyle()
}

extension EnvironmentValues {
    public var pickerStyle: any PickerStyle {
        get { self[PickerStyleKey.self] }
        set { self[PickerStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for pickers within this view hierarchy.
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View {
        environment(\.pickerStyle, style)
    }
}
