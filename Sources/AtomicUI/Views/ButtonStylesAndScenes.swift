import Foundation
@_spi(Host) import AtomicCore

// MARK: - Button Styles

/// A button style used in accessory bars (`SwiftUI.AccessoryBarButtonStyle`).
public struct AccessoryBarButtonStyle: _SystemButtonStyle {
    public init() {}
    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS)
        _AccessoryBarButton(configuration: configuration, hasLine: false)
        #else
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
        #endif
    }
}

/// An action-specific button style used in accessory bars (`SwiftUI.AccessoryBarActionButtonStyle`).
public struct AccessoryBarActionButtonStyle: _SystemButtonStyle {
    public init() {}
    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        #if os(macOS)
        _AccessoryBarButton(configuration: configuration, hasLine: true)
        #else
        configuration.label.opacity(configuration.isPressed ? 0.6 : 1)
        #endif
    }
}

nonisolated extension PrimitiveButtonStyle where Self == AccessoryBarButtonStyle {
    /// The buttons of the bar under a toolbar, such as those that narrow a search
    /// (`SwiftUI.PrimitiveButtonStyle.accessoryBar`).
    public static var accessoryBar: AccessoryBarButtonStyle { AccessoryBarButtonStyle() }
}

nonisolated extension PrimitiveButtonStyle where Self == AccessoryBarActionButtonStyle {
    /// The buttons of that bar that do something else with it (`SwiftUI.PrimitiveButtonStyle.accessoryBarAction`).
    public static var accessoryBarAction: AccessoryBarActionButtonStyle { AccessoryBarActionButtonStyle() }
}

/// A card-like button style (`SwiftUI.CardButtonStyle`).
public struct CardButtonStyle: _SystemButtonStyle {
    public init() {}
    public func _look(_ configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
    }
}

// MARK: - CircularGaugeStyle

/// A gauge style that displays a circular progress indicator (`SwiftUI.CircularGaugeStyle`).
public struct CircularGaugeStyle: _RemoveGlobalActorIsolation, GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label ?? AnyView(EmptyView())
            configuration.currentValueLabel ?? AnyView(EmptyView())
        }
    }
}

// MARK: - BackgroundTask & AssistiveAccess & ContentHoverEffect

/// An interface for registering background tasks (`SwiftUI.BackgroundTask`).
public struct BackgroundTask: Sendable {
    public init() {}
}

/// Settings and state for Assistive Access (`SwiftUI.AssistiveAccess`).
public struct AssistiveAccess: Sendable {
    public init() {}
}

/// A hover effect applied to interactive content (`SwiftUI.ContentHoverEffect`).
public struct ContentHoverEffect: Sendable {
    public init() {}
}
