import AtomicCore

/// Properties of a progress view being created (`SwiftUI.ProgressViewStyleConfiguration`).
public struct ProgressViewStyleConfiguration {
    /// A type-erased label for the progress view.
    public struct Label: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A type-erased current-value label for the progress view.
    public struct CurrentValueLabel: View {
        public typealias Body = AnyView
        public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// The completed fraction of the task represented by the progress view, or nil if indeterminate.
    public let fractionCompleted: Double?

    /// A view representing the label of the progress view.
    public let label: Label?

    /// A view representing the current value label of the progress view.
    public let currentValueLabel: CurrentValueLabel?

    public init(
        fractionCompleted: Double?,
        label: Label? = nil,
        currentValueLabel: CurrentValueLabel? = nil
    ) {
        self.fractionCompleted = fractionCompleted
        self.label = label
        self.currentValueLabel = currentValueLabel
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all progress views within a view hierarchy (`SwiftUI.ProgressViewStyle`).
public protocol ProgressViewStyle: Sendable {
    /// A view that represents the appearance of a progress view.
    associatedtype Body: View

    /// Creates a view that represents the body of a progress view.
    @ViewBuilder func makeBody(configuration: ProgressViewStyleConfiguration) -> Self.Body
}

/// A progress view style that displays progress along a horizontal track (`SwiftUI.LinearProgressViewStyle`).
public struct LinearProgressViewStyle: ProgressViewStyle {
    public init() {}

    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let label = configuration.label {
                label
            }
            // Track bar
            ZStack(alignment: .leading) {
                _WithControlPalette { palette in
                    Capsule()
                        .fill(palette.track)
                }
                .frame(height: 4)
                if let fraction = configuration.fractionCompleted {
                    GeometryReader { geo in
                        Capsule()
                            .fill(Color.accentColor)
                            .frame(width: max(geo.size.width * CGFloat(fraction), 4), height: 4)
                    }
                    .frame(height: 4)
                } else {
                    Capsule()
                        .fill(Color.accentColor)
                        .frame(width: 40, height: 4)
                }
            }
            if let valueLabel = configuration.currentValueLabel {
                valueLabel
            }
        }
    }
}

/// A progress view style that displays progress in a circle or spinner (`SwiftUI.CircularProgressViewStyle`).
public struct CircularProgressViewStyle: ProgressViewStyle {
    public init() {}

    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        VStack(spacing: 6) {
            ZStack {
                _WithControlPalette { palette in
                    Circle()
                        .stroke(palette.separator, lineWidth: 3)
                }
                    .frame(width: 20, height: 20)
                if let fraction = configuration.fractionCompleted {
                    Circle()
                        .trim(from: 0, to: CGFloat(fraction))
                        .stroke(Color.accentColor, lineWidth: 3)
                        .frame(width: 20, height: 20)
                } else {
                    Circle()
                        .trim(from: 0, to: 0.75)
                        .stroke(Color.accentColor, lineWidth: 3)
                        .frame(width: 20, height: 20)
                }
            }
            if let label = configuration.label {
                label
            }
        }
    }
}

extension ProgressViewStyle where Self == LinearProgressViewStyle {
    public static var linear: LinearProgressViewStyle { LinearProgressViewStyle() }
}

extension ProgressViewStyle where Self == CircularProgressViewStyle {
    public static var circular: CircularProgressViewStyle { CircularProgressViewStyle() }
}

extension ProgressViewStyle where Self == DefaultProgressViewStyle {
    public static var automatic: DefaultProgressViewStyle { DefaultProgressViewStyle() }
}

/// The default progress view style (`SwiftUI.DefaultProgressViewStyle`).
public struct DefaultProgressViewStyle: ProgressViewStyle {
    public init() {}

    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        LinearProgressViewStyle().makeBody(configuration: configuration)
    }
}

struct ProgressViewStyleKey: EnvironmentKey {
    static let defaultValue: any ProgressViewStyle = DefaultProgressViewStyle()
}

extension EnvironmentValues {
    var progressViewStyle: any ProgressViewStyle {
        get { self[ProgressViewStyleKey.self] }
        set { self[ProgressViewStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for progress views within this view hierarchy.
    public func progressViewStyle<S: ProgressViewStyle>(_ style: S) -> some View {
        environment(\.progressViewStyle, style)
    }
}
