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
        HStack {
            configuration.minimumValueLabel ?? AnyView(EmptyView())
            configuration.currentValueLabel ?? AnyView(EmptyView())
            configuration.maximumValueLabel ?? AnyView(EmptyView())
        }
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
        HStack {
            configuration.currentValueLabel ?? AnyView(EmptyView())
        }
    }
}

// MARK: - AccessoryLinearGaugeStyle

/// A gauge style that displays an accessory gauge as a segmented or continuous linear bar (`SwiftUI.AccessoryLinearGaugeStyle`).
public struct AccessoryLinearGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.currentValueLabel ?? AnyView(EmptyView())
        }
    }
}

// MARK: - LinearCapacityGaugeStyle

/// A gauge style that displays a gauge as a horizontal bar that fills based on capacity (`SwiftUI.LinearCapacityGaugeStyle`).
public struct LinearCapacityGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.minimumValueLabel ?? AnyView(EmptyView())
            configuration.currentValueLabel ?? AnyView(EmptyView())
            configuration.maximumValueLabel ?? AnyView(EmptyView())
        }
    }
}
