import Foundation
@_spi(Host) import AtomicCore
import struct AtomicKit.NSColor

/// Properties of a progress view being created (`SwiftUI.ProgressViewStyleConfiguration`).
public struct ProgressViewStyleConfiguration {
    /// A type-erased label for the progress view.
    public struct Label: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A type-erased current-value label for the progress view.
    public struct CurrentValueLabel: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// The completed fraction of the task represented by the progress view, or nil if indeterminate.
    public let fractionCompleted: Double?

    /// A view representing the label of the progress view.
    public let label: Label?

    /// The style that is drawing it.
    var styleInUse: Any.Type?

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
@MainActor @preconcurrency public protocol ProgressViewStyle: Sendable {
    /// A view that represents the appearance of a progress view.
    associatedtype Body: View
    typealias Configuration = ProgressViewStyleConfiguration

    /// Creates a view that represents the body of a progress view.
    @ViewBuilder func makeBody(configuration: ProgressViewStyleConfiguration) -> Self.Body
}

/// A progress view style that displays progress along a horizontal track (`SwiftUI.LinearProgressViewStyle`).
///
/// On the Mac, a capsule of 6 points inside an 18-point frame (3 inside 12 at the small sizes), filled in
/// the accent or tint in the key window and gray when inactive. Without a fraction, a shorter segment slides
/// across the track.
public struct LinearProgressViewStyle: _RemoveGlobalActorIsolation, ProgressViewStyle {
    private let tint: Color?

    public init() { tint = nil }

    /// The same with a color of its own (`SwiftUI.LinearProgressViewStyle.init(tint:)`).
    public init(tint: Color) { self.tint = tint }

    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _MacLinearProgress(configuration: configuration, ownTint: tint)
        #else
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
        #endif
    }
}

/// The capsule the linear bar draws, with the round ends of its height.
private func capsule(x: Double, y: Double = 0, width: Double, height: Double) -> Path {
    let radius = height / 2
    var path = Path()
    path.addRect(LayoutRect(x: x + radius, y: y, width: max(0, width - 2 * radius), height: height))
    path.addEllipse(in: LayoutRect(x: x, y: y, width: 2 * radius, height: height))
    path.addEllipse(in: LayoutRect(x: x + width - 2 * radius, y: y, width: 2 * radius, height: height))
    return path
}

#if os(macOS) || os(Windows)
/// The system accent color in sRGB, matching what AppKit draws for active progress indicators.
private func systemAccentColor() -> Color {
    let srgb = NSColor.systemControlAccentColor
    return Color(red: srgb.redComponent, green: srgb.greenComponent,
                 blue: srgb.blueComponent, opacity: srgb.alphaComponent)
}
#endif

/// The colors of the progress pieces as macOS 15 shows them: accent or tint in the key window, gray when inactive.
private struct _ProgressColors: Sendable {
    let track: Color
    let fill: Color
    let segment: Color
    let ray: Color

    init(dark: Bool, active: Bool = false, tint: Color? = nil) {
        let inactiveFill: Color
        if dark {
            track = Color(red: 1, green: 1, blue: 1, opacity: 0.02)
            inactiveFill = Color(red: 1, green: 1, blue: 1, opacity: 0.32)
            segment = Color(red: 1, green: 1, blue: 1, opacity: 0.1)
            ray = Color(red: 1, green: 1, blue: 1, opacity: 0.8)
        } else {
            track = Color(red: 224 / 255, green: 224 / 255, blue: 224 / 255)
            inactiveFill = Color(red: 185 / 255, green: 185 / 255, blue: 185 / 255)
            segment = Color(red: 218 / 255, green: 218 / 255, blue: 218 / 255)
            ray = Color(red: 168 / 255, green: 168 / 255, blue: 168 / 255)
        }
        if active {
            #if os(macOS) || os(Windows)
            fill = tint ?? systemAccentColor()
            #else
            fill = tint ?? .accentColor
            #endif
        } else {
            fill = inactiveFill
        }
    }
}

/// The linear bar as the Mac draws it.
private struct _MacLinearProgress: _RemoveGlobalActorIsolation, View {
    let configuration: ProgressViewStyleConfiguration
    /// The color given to the style, before the one around it.
    var ownTint: Color?
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlActiveState) private var activeState
    @Environment(\._tint) private var tint

    var body: some View {
        let colors = _ProgressColors(dark: colorScheme == .dark, active: activeState == .key, tint: ownTint ?? tint)
        let hasActiveTint = activeState == .key && (ownTint ?? tint) != nil
        let barHeight = controlSize == .mini || controlSize == .small ? 3.0 : 6.0
        let frameHeight = controlSize == .mini || controlSize == .small ? 12.0 : 18.0
        VStack(alignment: .leading, spacing: 0) {
            if let label = configuration.label {
                label
            }
            Group {
                if let fraction = configuration.fractionCompleted {
                    Canvas { context, size in
                        let y = ((size.height - barHeight) / 2).rounded(.down)
                        // The track is translucent black: over the window background it reads as the
                        // light gray of the track, and over any other background it keeps that hue.
                        context.fill(capsule(x: 0, y: y, width: size.width, height: barHeight),
                                     with: .color(Color(red: 0, green: 0, blue: 0, opacity: 0.045)))
                        let fillBar = capsule(x: 0, y: y, width: barHeight + (size.width - barHeight) * min(max(fraction, 0), 1), height: barHeight)
                        context.fill(fillBar, with: .color(colors.fill))
                        if hasActiveTint {
                            context.fill(fillBar, with: .color(Color(red: 0, green: 0, blue: 0, opacity: 0.11)))
                        }
                    }
                } else {
                    TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                        _MacLinearIndeterminateBar(colors: colors, barHeight: barHeight, frameHeight: frameHeight,
                                                   phase: _progressPhase(context.date, period: 1.8))
                    }
                }
            }
            .frame(minWidth: 0, idealWidth: 0, maxWidth: .infinity)
            .frame(height: frameHeight)
            if let valueLabel = configuration.currentValueLabel {
                valueLabel.font(.system(size: 11)).foregroundStyle(HierarchicalShapeStyle.secondary)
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
private struct _LinearProgressBar: _RemoveGlobalActorIsolation, View {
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
/// On the Mac, a ring of 32 points (16 at the small sizes) filled in the accent or tint in the key window and
/// gray when inactive; without a fraction, the burst of ten rays turns once a second.
public struct CircularProgressViewStyle: _RemoveGlobalActorIsolation, ProgressViewStyle {
    private let tint: Color?

    public init() { tint = nil }

    /// The same with a color of its own (`SwiftUI.CircularProgressViewStyle.init(tint:)`).
    public init(tint: Color) { self.tint = tint }

    public func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _MacCircularProgress(configuration: configuration, ownTint: tint)
        #else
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
        #endif
    }
}

/// The metrics of the circular progress of the Mac, by control size: the size of the view, the width of the
/// ring, and where each ray of the indeterminate spinner starts and ends.
struct _CircularProgressMetrics {
    let size: Double
    /// The room between the ring and its label.
    let spacing: Double
    let stroke: Double
    let rayInner: Double
    let rayOuter: Double
    let rayWidth: Double
}

extension ControlSize {
    /// The metrics of the circular progress of this size, as macOS sets them.
    var circularProgressMetrics: _CircularProgressMetrics {
        switch self {
        case .mini:
            _CircularProgressMetrics(size: 10, spacing: 3.8984375, stroke: 1.25, rayInner: 2.2, rayOuter: 4.7, rayWidth: 1.1)
        case .small:
            _CircularProgressMetrics(size: 16, spacing: 4.3203125, stroke: 2, rayInner: 3.5, rayOuter: 7.5, rayWidth: 1.8)
        case .regular, .large, .extraLarge:
            _CircularProgressMetrics(size: 32, spacing: 4.7421875, stroke: 3, rayInner: 6.5, rayOuter: 14.4, rayWidth: 3.2)
        }
    }

    /// The height of the linear bar of this size, as macOS sets it.
    var linearProgressHeight: Double {
        switch self {
        case .mini, .small: 3
        case .regular, .large, .extraLarge: 6
        }
    }
}

/// The circular progress as the Mac draws it.
private struct _MacCircularProgress: _RemoveGlobalActorIsolation, View {
    let configuration: ProgressViewStyleConfiguration
    /// The color given to the style, before the one around it.
    var ownTint: Color?
    @Environment(\.controlSize) private var controlSize
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlActiveState) private var activeState
    @Environment(\._tint) private var tint

    var body: some View {
        let colors = _ProgressColors(dark: colorScheme == .dark, active: activeState == .key, tint: ownTint ?? tint)
        let metrics = controlSize.circularProgressMetrics
        VStack(spacing: metrics.spacing) {
            if let fraction = configuration.fractionCompleted {
                Canvas { context, size in
                    let center = CGPoint(x: size.width / 2, y: size.height / 2)
                    let radius = (min(size.width, size.height) - metrics.stroke) / 2
                    var ring = Path()
                    ring.addEllipse(in: LayoutRect(x: center.x - radius, y: center.y - radius,
                                                   width: radius * 2, height: radius * 2))
                    context.stroke(ring, with: .color(colors.track), lineWidth: metrics.stroke)
                    // The arc starts at the top and turns clockwise over the fraction.
                    var arc = Path()
                    arc.move(to: LayoutPoint(x: point(on: center, radius: radius, at: -90).x,
                                          y: point(on: center, radius: radius, at: -90).y))
                    let total = 360 * fraction
                    let steps = max(1, Int(total / 10))
                    for step in 1...steps {
                        let pointStep = point(on: center, radius: radius, at: -90 + total * Double(step) / Double(steps))
                        arc.addLine(to: LayoutPoint(x: pointStep.x, y: pointStep.y))
                    }
                    context.stroke(arc, with: .color(colors.fill),
                                   style: StrokeStyle(lineWidth: metrics.stroke, lineCap: .round))
                }
                .frame(width: metrics.size, height: metrics.size)
            } else {
                TimelineView(.animation(minimumInterval: 1.0 / 30)) { context in
                    let phase = _progressPhase(context.date, period: 1)
                    burst(colors: colors, metrics: metrics)
                        .rotationEffect(.degrees(phase * 360))
                }
                .frame(width: metrics.size, height: metrics.size)
            }
            if let label = configuration.label {
                label
            }
        }
    }
}

/// The indeterminate linear bar: the segment that slides across the track.
private struct _MacLinearIndeterminateBar: _RemoveGlobalActorIsolation, View {
    let colors: _ProgressColors
    let barHeight: Double
    let frameHeight: Double
    let phase: Double

    var body: some View {
        Canvas { context, size in
            let y = ((size.height - barHeight) / 2).rounded(.down)
            let segment = size.width * 0.18
            context.fill(capsule(x: 0, y: y, width: size.width, height: barHeight), with: .color(colors.track))
            let segmentX = phase * (size.width - segment)
            context.fill(capsule(x: segmentX, y: y, width: segment, height: barHeight), with: .color(colors.segment))
        }
        .frame(height: frameHeight)
    }
}

/// The burst of ten rays the indeterminate spinner turns.
private func burst(colors: _ProgressColors, metrics: _CircularProgressMetrics) -> some View {
    Canvas { context, size in
        let center = CGPoint(x: size.width / 2, y: size.height / 2)
        for k in 0..<10 {
            let angle = (Double(k) * 36 - 90) * Double.pi / 180
            var ray = Path()
            ray.move(to: LayoutPoint(x: center.x + cos(angle) * metrics.rayInner,
                                     y: center.y + sin(angle) * metrics.rayInner))
            ray.addLine(to: LayoutPoint(x: center.x + cos(angle) * metrics.rayOuter,
                                        y: center.y + sin(angle) * metrics.rayOuter))
            context.stroke(ray, with: .color(colors.ray.opacity(1 - 0.09 * Double(k))),
                           style: StrokeStyle(lineWidth: metrics.rayWidth, lineCap: .round))
        }
    }
    .frame(width: metrics.size, height: metrics.size)
}

/// The point of the ring at `degrees`, measured from the top.
private func point(on center: CGPoint, radius: Double, at degrees: Double) -> CGPoint {
    let angle = degrees * Double.pi / 180
    return CGPoint(x: center.x + cos(angle) * radius, y: center.y + sin(angle) * radius)
}

nonisolated extension ProgressViewStyle where Self == LinearProgressViewStyle {
    public static var linear: LinearProgressViewStyle { LinearProgressViewStyle() }
}

nonisolated extension ProgressViewStyle where Self == CircularProgressViewStyle {
    public static var circular: CircularProgressViewStyle { CircularProgressViewStyle() }
}

nonisolated extension ProgressViewStyle where Self == DefaultProgressViewStyle {
    public static var automatic: DefaultProgressViewStyle { DefaultProgressViewStyle() }
}

/// The default progress view style (`SwiftUI.DefaultProgressViewStyle`).
public struct DefaultProgressViewStyle: _RemoveGlobalActorIsolation, ProgressViewStyle {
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

nonisolated extension View {
    /// Sets the style for progress views within this view hierarchy.
    public func progressViewStyle<S: ProgressViewStyle>(_ style: S) -> some View {
        environment(\.progressViewStyle, style)
    }
}
