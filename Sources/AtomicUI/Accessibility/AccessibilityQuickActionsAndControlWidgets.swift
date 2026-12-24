import AtomicCore

// MARK: - AccessibilityQuickActionStyle Protocol & Implementations

/// A style that dictates the visual appearance of an accessibility quick action (`SwiftUI.AccessibilityQuickActionStyle`).
public protocol AccessibilityQuickActionStyle: Sendable {}

/// An outline style for accessibility quick actions (`SwiftUI.AccessibilityQuickActionOutlineStyle`).
public struct AccessibilityQuickActionOutlineStyle: AccessibilityQuickActionStyle {
    public init() {}
}

/// A prompt style for accessibility quick actions (`SwiftUI.AccessibilityQuickActionPromptStyle`).
public struct AccessibilityQuickActionPromptStyle: AccessibilityQuickActionStyle {
    public init() {}
}

/// Internal concrete style for accessibility quick actions (`SwiftUI._AccessibilityQuickActionStyle`).
public struct _AccessibilityQuickActionStyle: AccessibilityQuickActionStyle {
    public init() {}
}

extension AccessibilityQuickActionStyle where Self == AccessibilityQuickActionOutlineStyle {
    public static var outline: AccessibilityQuickActionOutlineStyle { AccessibilityQuickActionOutlineStyle() }
}

extension AccessibilityQuickActionStyle where Self == AccessibilityQuickActionPromptStyle {
    public static var prompt: AccessibilityQuickActionPromptStyle { AccessibilityQuickActionPromptStyle() }
}

// MARK: - View Modifiers

struct AccessibilityQuickActionStyleKey: EnvironmentKey {
    static let defaultValue: any AccessibilityQuickActionStyle = AccessibilityQuickActionOutlineStyle()
}

extension EnvironmentValues {
    public var accessibilityQuickActionStyle: any AccessibilityQuickActionStyle {
        get { self[AccessibilityQuickActionStyleKey.self] }
        set { self[AccessibilityQuickActionStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the style for accessibility quick actions within this view hierarchy.
    public func accessibilityQuickActionStyle<S: AccessibilityQuickActionStyle>(_ style: S) -> some View {
        environment(\.accessibilityQuickActionStyle, style)
    }
}

// MARK: - ControlWidgetConfiguration

/// A type that describes the configuration of a control widget (`SwiftUI.ControlWidgetConfiguration`).
@MainActor @preconcurrency public protocol ControlWidgetConfiguration {
    associatedtype Body: ControlWidgetConfiguration

    @ControlWidgetConfigurationBuilder var body: Self.Body { get }
}

/// An empty control widget configuration (`SwiftUI.EmptyControlWidgetConfiguration`).
public struct EmptyControlWidgetConfiguration: _RemoveGlobalActorIsolation, ControlWidgetConfiguration {
    public init() {}
    public var body: EmptyControlWidgetConfiguration { self }
}

/// A result builder that constructs control widget configurations (`SwiftUI.ControlWidgetConfigurationBuilder`).
@resultBuilder
public struct ControlWidgetConfigurationBuilder {
    public static func buildBlock() -> EmptyControlWidgetConfiguration {
        EmptyControlWidgetConfiguration()
    }

    public static func buildBlock<C: ControlWidgetConfiguration>(_ config: C) -> C {
        config
    }
}

// MARK: - ControlWidgetTemplate

/// A template for creating control widgets (`SwiftUI.ControlWidgetTemplate`).
@MainActor @preconcurrency public protocol ControlWidgetTemplate {
    associatedtype Body: ControlWidgetTemplate

    @ControlWidgetTemplateBuilder var body: Self.Body { get }
}

/// An empty control widget template (`SwiftUI.EmptyControlWidgetTemplate`).
public struct EmptyControlWidgetTemplate: _RemoveGlobalActorIsolation, ControlWidgetTemplate {
    public init() {}
    public var body: EmptyControlWidgetTemplate { self }
}

/// A result builder that constructs control widget templates (`SwiftUI.ControlWidgetTemplateBuilder`).
@resultBuilder
public struct ControlWidgetTemplateBuilder {
    public static func buildBlock() -> EmptyControlWidgetTemplate {
        EmptyControlWidgetTemplate()
    }

    public static func buildBlock<T: ControlWidgetTemplate>(_ template: T) -> T {
        template
    }
}

// MARK: - ControlWidget Protocol

/// A control widget that can be presented in system control spaces (`SwiftUI.ControlWidget`).
@MainActor @preconcurrency public protocol ControlWidget {
    associatedtype Body: ControlWidgetConfiguration

    @ControlWidgetConfigurationBuilder var body: Self.Body { get }
}

// MARK: - _ControlWidgetAdaptor

/// Internal adaptor for hosting and bridging control widgets (`SwiftUI._ControlWidgetAdaptor`).
public struct _ControlWidgetAdaptor<Widget: ControlWidget>: _RemoveGlobalActorIsolation, View {
    public let widget: Widget

    public init(_ widget: Widget) {
        self.widget = widget
    }

    public var body: AnyView {
        AnyView(EmptyView())
    }
}
