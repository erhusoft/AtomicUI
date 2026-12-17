import Foundation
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
///
/// The bar is drawn with a `Canvas`, so it fills exactly the width it is given. Without a fraction, a
/// segment slides across the track once every 1.2 seconds.
public struct LinearProgressViewStyle: ProgressViewStyle {
    public init() {}

    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            if let label = configuration.label {
                label
            }
            _WithControlPalette { palette in
                if let fraction = configuration.fractionCompleted {
                    _LinearProgressBar(track: palette.track, accent: palette.accent, fraction: fraction, phase: nil)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                        _LinearProgressBar(track: palette.track, accent: palette.accent, fraction: 0.25,
                                           phase: _progressPhase(context.date, period: 1.2))
                    }
                }
            }
            .frame(height: 4)
            if let valueLabel = configuration.currentValueLabel {
                valueLabel
            }
        }
    }
}

/// Where a repeating motion is, from 0 to 1, at a date.
func _progressPhase(_ date: Date, period: Double) -> Double {
    let time = date.timeIntervalSinceReferenceDate
    return (time - (time / period).rounded(.down) * period) / period
}

/// A track and its filled part; with a phase, the filled part slides from the leading edge to the trailing one.
private struct _LinearProgressBar: View {
    let track: Color
    let accent: Color
    let fraction: Double
    let phase: Double?

    var body: some View {
        Canvas { [track, accent, fraction, phase] context, size in
            context.fill(Path(LayoutRect(origin: .zero, size: size)), with: .color(track))
            let width = size.width * fraction
            let x = phase.map { $0 * (size.width - width) } ?? 0
            guard width > 0 else { return }
            context.fill(Path(LayoutRect(x: x, y: 0, width: width, height: size.height)), with: .color(accent))
        }
    }
}

/// A progress view style that displays progress in a circle or spinner (`SwiftUI.CircularProgressViewStyle`).
///
/// Without a fraction, a three-quarter arc turns once a second.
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
                    _WithControlPalette { palette in
                        Circle()
                            .trim(from: 0, to: CGFloat(fraction))
                            .stroke(palette.accent, lineWidth: 3)
                    }
                        .frame(width: 20, height: 20)
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                        _WithControlPalette { palette in
                            Circle()
                                .trim(from: 0, to: 0.75)
                                .stroke(palette.accent, lineWidth: 3)
                        }
                            .frame(width: 20, height: 20)
                            .rotationEffect(.degrees(_progressPhase(context.date, period: 1) * 360))
                    }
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

    /// A spinner while the amount of work is unknown, as on macOS, and a bar once it is known.
    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        if configuration.fractionCompleted == nil {
            CircularProgressViewStyle().makeBody(configuration: configuration)
        } else {
            LinearProgressViewStyle().makeBody(configuration: configuration)
        }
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
