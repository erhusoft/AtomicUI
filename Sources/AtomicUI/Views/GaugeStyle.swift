import Foundation
import AtomicCore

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
public protocol GaugeStyle: Sendable {
    associatedtype Body: View
    @ViewBuilder func makeBody(configuration: Configuration) -> Self.Body
    typealias Configuration = GaugeStyleConfiguration
}

// MARK: - DefaultGaugeStyle

/// The default style for gauges (`SwiftUI.DefaultGaugeStyle`).
public struct DefaultGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: nil)
    }
}

// MARK: - AccessoryCircularCapacityGaugeStyle

/// A gauge style that displays an accessory gauge as a circular capacity indicator (`SwiftUI.AccessoryCircularCapacityGaugeStyle`).
public struct AccessoryCircularCapacityGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.label ?? AnyView(EmptyView())
            configuration.currentValueLabel ?? AnyView(EmptyView())
        }
    }
}

// MARK: - AccessoryCircularGaugeStyle

/// A gauge style that displays an accessory gauge as an open circular ring (`SwiftUI.AccessoryCircularGaugeStyle`).
public struct AccessoryCircularGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        VStack {
            configuration.currentValueLabel ?? AnyView(EmptyView())
        }
    }
}

// MARK: - AccessoryLinearCapacityGaugeStyle

/// A gauge style that displays an accessory gauge as a linear bar showing remaining capacity (`SwiftUI.AccessoryLinearCapacityGaugeStyle`).
public struct AccessoryLinearCapacityGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: nil)
    }
}

// MARK: - AccessoryLinearGaugeStyle

/// A gauge style that displays an accessory gauge as a segmented or continuous linear bar (`SwiftUI.AccessoryLinearGaugeStyle`).
public struct AccessoryLinearGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: nil)
    }
}

// MARK: - LinearCapacityGaugeStyle

/// A gauge style that displays a gauge as a horizontal bar that fills based on capacity (`SwiftUI.LinearCapacityGaugeStyle`).
public struct LinearCapacityGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        _LinearCapacityGaugeBody(configuration: configuration, explicitTint: nil)
    }
}

// MARK: - GaugeStyle Environment & Static Accessors

extension GaugeStyle where Self == DefaultGaugeStyle {
    public static var automatic: DefaultGaugeStyle { DefaultGaugeStyle() }
}

extension GaugeStyle where Self == LinearCapacityGaugeStyle {
    public static var linearCapacity: LinearCapacityGaugeStyle { LinearCapacityGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryLinearCapacityGaugeStyle {
    public static var accessoryLinearCapacity: AccessoryLinearCapacityGaugeStyle { AccessoryLinearCapacityGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryLinearGaugeStyle {
    public static var accessoryLinear: AccessoryLinearGaugeStyle { AccessoryLinearGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryCircularCapacityGaugeStyle {
    public static var accessoryCircularCapacity: AccessoryCircularCapacityGaugeStyle { AccessoryCircularCapacityGaugeStyle() }
}

extension GaugeStyle where Self == AccessoryCircularGaugeStyle {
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

extension View {
    public func gaugeStyle<S: GaugeStyle>(_ style: S) -> some View {
        environment(\.gaugeStyle, style)
    }
}

/// Linear capacity gauge layout and bar matching macOS 15 (`NSLevelIndicator` continuous capacity style):
/// centered label above, optional min/max labels flanking a 16-point rounded bar, optional current value below.
struct _LinearCapacityGaugeBody: View {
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

        VStack(spacing: 4) {
            VStack(spacing: 8) {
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
            }
            if let current = configuration.currentValueLabel {
                current
            }
        }
    }
}
