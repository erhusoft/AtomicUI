import Foundation
import AtomicCore

// MARK: - Button Styles

/// A button style used in accessory bars (`SwiftUI.AccessoryBarButtonStyle`).
public struct AccessoryBarButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        _WithControlPalette { palette in
            configuration.label
                .font(.system(size: 12))
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(configuration.isPressed ? palette.pressedButton : Color.clear)
                )
        }
        .opacity(configuration.isPressed ? 0.85 : 1.0)
    }
}

/// An action-specific button style used in accessory bars (`SwiftUI.AccessoryBarActionButtonStyle`).
public struct AccessoryBarActionButtonStyle: ButtonStyle {
    public init() {}
    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        _WithControlPalette { palette in
            configuration.label
                .font(.system(size: 12, weight: .medium))
                .foregroundColor(palette.accent)
                .padding(.horizontal, 8)
                .padding(.vertical, 3)
                .background(
                    RoundedRectangle(cornerRadius: 5)
                        .fill(configuration.isPressed ? palette.subtle : Color.clear)
                )
        }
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
