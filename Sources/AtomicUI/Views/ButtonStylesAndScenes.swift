import Foundation
import AtomicCore

// MARK: - Button Styles

/// A button style used in accessory bars (`SwiftUI.AccessoryBarButtonStyle`).
public struct AccessoryBarButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
    }
}

/// An action-specific button style used in accessory bars (`SwiftUI.AccessoryBarActionButtonStyle`).
public struct AccessoryBarActionButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
    }
}

/// A card-like button style (`SwiftUI.CardButtonStyle`).
public struct CardButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
    }
}

// MARK: - CircularGaugeStyle

/// A gauge style that displays a circular progress indicator (`SwiftUI.CircularGaugeStyle`).
public struct CircularGaugeStyle: GaugeStyle {
    public init() {}

    public func makeBody(configuration: Configuration) -> some View {
        HStack {
            configuration.label ?? AnyView(EmptyView())
            configuration.currentValueLabel ?? AnyView(EmptyView())
        }
    }
}

// MARK: - Window Placement

/// Context provided to determine custom window placement (`SwiftUI.WindowPlacementContext`).
public struct WindowPlacementContext: Sendable {
    public init() {}
}

/// The placement specification for a window (`SwiftUI.WindowPlacement`).
public struct WindowPlacement: Sendable {
    public init() {}
}

// MARK: - AlertScene

/// A scene that presents an alert (`SwiftUI.AlertScene`).
public struct AlertScene<Content: View>: Scene {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some Scene {
        WindowGroup {
            content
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
