import Foundation
@_spi(Host) import AtomicCore

// MARK: - GaugeStyleConfiguration

/// The properties of a gauge instance being styled (`SwiftUI.GaugeStyleConfiguration`).
public struct GaugeStyleConfiguration {
    public var currentValueLabel: AnyView?
    public var minimumValueLabel: AnyView?
    public var maximumValueLabel: AnyView?
    public var label: AnyView?
    public var value: Double

    public init(
        value: Double = 0.0,
        currentValueLabel: AnyView? = nil,
        minimumValueLabel: AnyView? = nil,
        maximumValueLabel: AnyView? = nil,
        label: AnyView? = nil
    ) {
        self.value = value
        self.currentValueLabel = currentValueLabel
        self.minimumValueLabel = minimumValueLabel
        self.maximumValueLabel = maximumValueLabel
        self.label = label
    }
}

extension GaugeStyleConfiguration: @unchecked Sendable {}

// MARK: - GaugeStyle Protocol

/// A type that applies a custom appearance and interaction to all gauges within a view hierarchy (`SwiftUI.GaugeStyle`).
@MainActor @preconcurrency public protocol GaugeStyle: Sendable {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Configuration) -> Self.Body
    typealias Configuration = GaugeStyleConfiguration
}

// MARK: - DefaultGaugeStyle

/// The default style for gauges (`SwiftUI.DefaultGaugeStyle`).
public struct DefaultGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: nil)
    }
}

// MARK: - AccessoryCircularCapacityGaugeStyle

/// A gauge style that displays an accessory gauge as a circular capacity indicator (`SwiftUI.AccessoryCircularCapacityGaugeStyle`).
public struct AccessoryCircularCapacityGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _AccessoryRing(configuration: configuration, isCapacity: true)
    }
}

// MARK: - AccessoryCircularGaugeStyle

/// A gauge style that displays an accessory gauge as an open circular ring (`SwiftUI.AccessoryCircularGaugeStyle`).
public struct AccessoryCircularGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _AccessoryRing(configuration: configuration, isCapacity: false)
    }
}

// MARK: - AccessoryLinearCapacityGaugeStyle

/// A gauge style that displays an accessory gauge as a linear bar showing remaining capacity (`SwiftUI.AccessoryLinearCapacityGaugeStyle`).
public struct AccessoryLinearCapacityGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
HStack(spacing: 8) {
            if let minimum = configuration.minimumValueLabel { minimum }
            LinearProgressViewStyle().makeBody(configuration: ProgressViewStyleConfiguration(
                fractionCompleted: configuration.value,
                label: configuration.label.map { ProgressViewStyleConfiguration.Label($0) },
                currentValueLabel: configuration.currentValueLabel.map { ProgressViewStyleConfiguration.CurrentValueLabel($0) }))
            if let maximum = configuration.maximumValueLabel { maximum }
        }
    }
}

// MARK: - AccessoryLinearGaugeStyle

/// A gauge style that displays an accessory gauge as a segmented or continuous linear bar (`SwiftUI.AccessoryLinearGaugeStyle`).
public struct AccessoryLinearGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _AccessoryLine(configuration: configuration)
    }
}

// MARK: - LinearCapacityGaugeStyle

/// A gauge style that displays a gauge as a horizontal bar that fills based on capacity (`SwiftUI.LinearCapacityGaugeStyle`).
public struct LinearCapacityGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: nil)
    }
}

// MARK: - GaugeStyle Environment & Static Accessors

nonisolated extension GaugeStyle where Self == DefaultGaugeStyle {
    public static var automatic: DefaultGaugeStyle { DefaultGaugeStyle() }
}

nonisolated extension GaugeStyle where Self == LinearCapacityGaugeStyle {
    public static var linearCapacity: LinearCapacityGaugeStyle { LinearCapacityGaugeStyle() }
}

nonisolated extension GaugeStyle where Self == AccessoryLinearCapacityGaugeStyle {
    public static var accessoryLinearCapacity: AccessoryLinearCapacityGaugeStyle { AccessoryLinearCapacityGaugeStyle() }
}

nonisolated extension GaugeStyle where Self == AccessoryLinearGaugeStyle {
    public static var accessoryLinear: AccessoryLinearGaugeStyle { AccessoryLinearGaugeStyle() }
}

nonisolated extension GaugeStyle where Self == AccessoryCircularCapacityGaugeStyle {
    public static var accessoryCircularCapacity: AccessoryCircularCapacityGaugeStyle { AccessoryCircularCapacityGaugeStyle() }
}

nonisolated extension GaugeStyle where Self == AccessoryCircularGaugeStyle {
    public static var accessoryCircular: AccessoryCircularGaugeStyle { AccessoryCircularGaugeStyle() }
}

private struct GaugeStyleKey: EnvironmentKey {
    static let defaultValue: any GaugeStyle = DefaultGaugeStyle()
}

extension EnvironmentValues {
    public var gaugeStyle: any GaugeStyle {
        get { self[GaugeStyleKey.self] }
        set { self[GaugeStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func gaugeStyle<S: GaugeStyle>(_ style: S) -> some View {
        environment(\.gaugeStyle, style)
    }
}

extension EnvironmentValues {
    /// The colors a gauge goes through from its start to its end, or `nil` to use the one of the text.
    fileprivate var gaugeGradient: Gradient? {
        get { self[GaugeGradientKey.self] }
        set { self[GaugeGradientKey.self] = newValue }
    }
}

private struct GaugeGradientKey: EnvironmentKey { static let defaultValue: Gradient? = nil }

nonisolated extension View {
    /// Colors the gauges inside from their start to their end (`SwiftUI.View.tint(_:)`).
    nonisolated public func tint(_ gradient: Gradient) -> some View {
        environment(\.gaugeGradient, gradient)
    }
}

extension Gradient {
    /// The color at a point between its start and its end.
    fileprivate func color(at location: Double) -> Color {
        guard let next = stops.firstIndex(where: { $0.location >= location }) else { return stops.last?.color ?? .primary }
        guard next > 0 else { return stops[0].color }
        let from = stops[next - 1], to = stops[next]
        return from.color.mix(with: to.color, by: (location - from.location) / max(to.location - from.location, 1e-9), in: .device)
    }

    /// The same gradient with its end colors going on for `part` of its length at each side.
    fileprivate func held(by part: Double) -> Gradient {
        Gradient(stops: stops.map { Stop(color: $0.color, location: ($0.location + part) / (1 + 2 * part)) })
    }
}

/// The ring of the circular gauges, 58 points across: open below with a dot where the value is, or closed and filled
/// up to it.
private struct _AccessoryRing: _RemoveGlobalActorIsolation, View {
    let configuration: GaugeStyleConfiguration
    let isCapacity: Bool
    @Environment(\._tint) private var tint
    @Environment(\.gaugeGradient) private var gradient
    private static let width = 5.4

    private struct Arc: Shape {
        let from: Double
        let to: Double
        func path(in rect: LayoutRect) -> Path {
            var path = Path()
            path.addArc(center: .init(x: rect.midX, y: rect.midY), radius: (rect.width - _AccessoryRing.width) / 2,
                        startAngle: .degrees(from), endAngle: .degrees(to), clockwise: false)
            return path
        }
    }

    var body: some View {
        let hasBounds = configuration.minimumValueLabel != nil
        // Labels at the ends take up some of the opening.
        let start = isCapacity ? -90.0 : hasBounds ? 150 : 135
        let sweep = isCapacity ? 360.0 : hasBounds ? 240 : 270
        let angle = start + sweep * configuration.value
        let stroke = StrokeStyle(lineWidth: Self.width, lineCap: .round)
        let paint = AnyShapeStyle(gradient.map {
            // The round ends take the colors at the ends, so the gradient goes a little further.
            AnyShapeStyle(AngularGradient(gradient: isCapacity ? $0 : $0.held(by: 20 / sweep), center: .center,
                                          startAngle: .degrees(isCapacity ? start : start - 20),
                                          endAngle: .degrees(isCapacity ? start + sweep : start + sweep + 20)))
        } ?? tint.map { AnyShapeStyle($0) } ?? AnyShapeStyle(Color.primary))
        ZStack {
            if isCapacity {
                Circle().inset(by: Self.width / 2).stroke(paint, lineWidth: Self.width).opacity(0.3)
                Arc(from: start, to: angle).stroke(paint, style: stroke)
            } else {
                Arc(from: start, to: start + sweep).stroke(paint, style: stroke)
                    .mask {
                        Hole(center: point(angle), radius: 4.9).fill(Color.black, style: FillStyle(eoFill: true))
                    }
                Arc(from: angle, to: angle + 0.1)
                    .stroke(gradient.map { AnyShapeStyle($0.color(at: configuration.value)) } ?? paint, style: stroke)
            }
            if let current = configuration.currentValueLabel {
                current.font(.system(size: isCapacity ? 26 : 24, weight: .medium))
                    .lineLimit(1).minimumScaleFactor(0.5)
                    .frame(maxWidth: isCapacity ? 44 : 42)
                    .offset(y: isCapacity ? 0.5 : -0.5)
            }
            if !isCapacity {
                Group {
                    if let minimum = configuration.minimumValueLabel, let maximum = configuration.maximumValueLabel {
                        HStack(spacing: 0) {
                            minimum.frame(maxWidth: .infinity)
                            maximum.frame(maxWidth: .infinity)
                        }
                        .frame(width: 48)
                    } else if let label = configuration.label {
                        label.frame(maxWidth: 32)
                    }
                }
                .font(.system(size: 10.5, weight: .medium))
                .lineLimit(1).minimumScaleFactor(0.5)
                .offset(y: 20)
            }
        }
        .frame(width: 58, height: 58)
    }

    private func point(_ angle: Double) -> LayoutPoint {
        let radius = (58 - Self.width) / 2, radians = angle * .pi / 180
        return LayoutPoint(x: 29 + radius * cos(radians), y: 29 + radius * sin(radians))
    }

    /// Everything but a circle.
    private struct Hole: Shape {
        let center: LayoutPoint
        let radius: Double
        func path(in rect: LayoutRect) -> Path {
            var path = Path(LayoutRect(x: rect.minX - 8, y: rect.minY - 8, width: rect.width + 16, height: rect.height + 16))
            path.addEllipse(in: LayoutRect(x: center.x - radius, y: center.y - radius, width: 2 * radius, height: 2 * radius))
            return path
        }
    }
}

/// The bar of the linear gauge of accessories: 8 points tall, with a dot where the value is.
private struct _AccessoryLine: _RemoveGlobalActorIsolation, View {
    let configuration: GaugeStyleConfiguration
    @Environment(\._tint) private var tint
    @Environment(\.gaugeGradient) private var gradient
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let color = (tint ?? Color.primary)
        let value = configuration.value
        HStack(spacing: 8) {
            if let first = configuration.minimumValueLabel ?? configuration.currentValueLabel {
                first.font(.system(size: 17, weight: .semibold))
            }
            ZStack {
                if let gradient {
                    Capsule().fill(LinearGradient(gradient: gradient, startPoint: .leading, endPoint: .trailing))
                } else {
                    Capsule().fill(color)
                }
            }
            .mask { _LineMarker(value: value, part: .bar).fill(Color.black, style: FillStyle(eoFill: true)) }
            .overlay { _LineMarker(value: value, part: .dot).fill(gradient?.color(at: value) ?? color) }
            .frame(height: 8)
            if let last = configuration.maximumValueLabel {
                last.font(.system(size: 17, weight: .semibold))
            }
        }
        .frame(height: 8)
    }
}

private struct _LineMarker: Shape {
    enum Part { case bar, dot }
    let value: Double
    let part: Part

    func path(in rect: LayoutRect) -> Path {
        let radius = part == .dot ? rect.height / 2 : 7.4
        let x = rect.minX + rect.height / 2 + (rect.width - rect.height) * value
        let circle = LayoutRect(x: x - radius, y: rect.midY - radius, width: 2 * radius, height: 2 * radius)
        guard part == .bar else { return Path(ellipseIn: circle) }
        var path = Path(LayoutRect(x: rect.minX - 8, y: rect.minY - 8, width: rect.width + 16, height: rect.height + 16))
        path.addEllipse(in: circle)
        return path
    }
}

/// Linear capacity gauge layout and bar matching macOS 15 (`NSLevelIndicator` continuous capacity style):
/// centered label above, optional min/max labels flanking a 16-point rounded bar, optional current value below.
struct _LinearCapacityGaugeBody: _RemoveGlobalActorIsolation, View {
    let configuration: GaugeStyleConfiguration
    let explicitTint: Color?
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._tint) private var environmentTint

    var body: some View {
        let dark = colorScheme == .dark
        let fraction = min(max(configuration.value, 0), 1)
        let defaultGreen = dark
            ? Color(red: 48.0 / 255.0, green: 209.0 / 255.0, blue: 88.0 / 255.0)
            : Color(red: 40.0 / 255.0, green: 205.0 / 255.0, blue: 65.0 / 255.0)
        let fill = explicitTint ?? environmentTint ?? defaultGreen
        let track = dark ? Color(white: 1, opacity: 0.10) : Color(white: 0, opacity: 0.072)
        let border = dark ? Color(white: 1, opacity: 0.15) : Color(white: 0, opacity: 0.13)

        VStack {
            if let label = configuration.label {
                label
            }
            HStack(spacing: 8) {
                if let minLabel = configuration.minimumValueLabel {
                    minLabel
                }
                Canvas { context, size in
                    let rect = LayoutRect(x: 0, y: 0, width: size.width, height: size.height)
                    let outer = RoundedRectangle(cornerRadius: 3).path(in: rect)
                    context.fill(outer, with: .color(track))
                    if fraction > 0 {
                        let fillWidth = size.width * fraction
                        var clipped = context
                        clipped.clip(to: outer)
                        clipped.fill(Path(LayoutRect(x: 0, y: 0, width: fillWidth, height: size.height)),
                                     with: .color(fill))
                    }
                    let inset = LayoutRect(x: 0.5, y: 0.5, width: max(0, size.width - 1), height: max(0, size.height - 1))
                    context.stroke(RoundedRectangle(cornerRadius: 2.5).path(in: inset),
                                   with: .color(border), lineWidth: 1)
                }
                .frame(height: 16)
                if let maxLabel = configuration.maximumValueLabel {
                    maxLabel
                }
            }
            ._standardSpacing()
            if let current = configuration.currentValueLabel {
                current
            }
        }
    }
}
