import AtomicCore

// MARK: - ControlGroupStyle

/// Properties of a control group being created (`SwiftUI.ControlGroupStyleConfiguration`).
public struct ControlGroupStyleConfiguration {
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    /// A type-erased content view for the control group.
    public struct Content: View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// The content of the control group.
    public let content: Content

    public init(content: Content) {
        self.content = content
    }
}

/// A type that applies standard appearance and interaction behavior to all control groups within a view hierarchy (`SwiftUI.ControlGroupStyle`).
public protocol ControlGroupStyle: Sendable {
    /// A view representing the appearance of a control group.
    associatedtype Body: View
    typealias Configuration = ControlGroupStyleConfiguration

    /// Creates a view that represents the body of a control group.
    @ViewBuilder func makeBody(configuration: ControlGroupStyleConfiguration) -> Self.Body
}

/// The default control group style (`SwiftUI.AutomaticControlGroupStyle`).
public struct AutomaticControlGroupStyle: ControlGroupStyle {
    public init() {}

    public func makeBody(configuration: ControlGroupStyleConfiguration) -> AnyView {
        AnyView(configuration.content)
    }
}

extension ControlGroupStyle where Self == AutomaticControlGroupStyle {
    /// The default control group style based on the current context.
    public static var automatic: AutomaticControlGroupStyle { AutomaticControlGroupStyle() }
}

struct ControlGroupStyleKey: EnvironmentKey {
    static let defaultValue: any ControlGroupStyle = AutomaticControlGroupStyle()
}

extension EnvironmentValues {
    public var controlGroupStyle: any ControlGroupStyle {
        get { self[ControlGroupStyleKey.self] }
        set { self[ControlGroupStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for control groups within this view.
    public func controlGroupStyle<S: ControlGroupStyle>(_ style: S) -> some View {
        environment(\.controlGroupStyle, style)
    }
}

// MARK: - DisclosureGroupStyle

/// The properties of a disclosure group instance (`SwiftUI.DisclosureGroupStyleConfiguration`).
public struct DisclosureGroupStyleConfiguration {
    /// A type-erased content view for the disclosure group.
    public struct Content: View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A type-erased label view for the disclosure group.
    public struct Label: View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A Boolean value that indicates whether the disclosure group is expanded.
    public let isExpanded: Bool

    /// A view that represents the content of the disclosure group.
    public let content: Content

    /// A view that represents the label of the disclosure group.
    public let label: Label

    public init(isExpanded: Bool, content: Content, label: Label) {
        self.isExpanded = isExpanded
        self.content = content
        self.label = label
    }
}

/// A type that applies standard appearance and interaction behavior to all disclosure groups within a view hierarchy (`SwiftUI.DisclosureGroupStyle`).
public protocol DisclosureGroupStyle: Sendable {
    /// A view representing the appearance of a disclosure group.
    associatedtype Body: View
    typealias Configuration = DisclosureGroupStyleConfiguration

    /// Creates a view that represents the body of a disclosure group.
    @ViewBuilder func makeBody(configuration: DisclosureGroupStyleConfiguration) -> Self.Body
}

/// The default disclosure group style (`SwiftUI.AutomaticDisclosureGroupStyle`).
public struct AutomaticDisclosureGroupStyle: DisclosureGroupStyle {
    public init() {}

    public func makeBody(configuration: DisclosureGroupStyleConfiguration) -> AnyView {
        if configuration.isExpanded {
            return AnyView(
                VStack(alignment: .leading, spacing: 4) {
                    configuration.label
                    configuration.content
                        .padding(.leading, 12)
                }
            )
        } else {
            return AnyView(
                VStack(alignment: .leading, spacing: 4) {
                    configuration.label
                }
            )
        }
    }
}

extension DisclosureGroupStyle where Self == AutomaticDisclosureGroupStyle {
    /// The default disclosure group style based on the current context.
    public static var automatic: AutomaticDisclosureGroupStyle { AutomaticDisclosureGroupStyle() }
}

struct DisclosureGroupStyleKey: EnvironmentKey {
    static let defaultValue: any DisclosureGroupStyle = AutomaticDisclosureGroupStyle()
}

extension EnvironmentValues {
    public var disclosureGroupStyle: any DisclosureGroupStyle {
        get { self[DisclosureGroupStyleKey.self] }
        set { self[DisclosureGroupStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for disclosure groups within this view.
    public func disclosureGroupStyle<S: DisclosureGroupStyle>(_ style: S) -> some View {
        environment(\.disclosureGroupStyle, style)
    }
}

// MARK: - AutomaticFormStyle

/// The default form style based on the current context (`SwiftUI.AutomaticFormStyle`).
public struct AutomaticFormStyle: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticLabeledContentStyle

/// The default labeled content style based on the current context (`SwiftUI.AutomaticLabeledContentStyle`).
public struct AutomaticLabeledContentStyle: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticNavigationSplitViewStyle

/// The default navigation split view style based on the current context (`SwiftUI.AutomaticNavigationSplitViewStyle`).
public struct AutomaticNavigationSplitViewStyle: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticNavigationTransition

/// The default navigation transition based on the current context (`SwiftUI.AutomaticNavigationTransition`).
public struct AutomaticNavigationTransition: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticPresentationSizing

/// The default presentation sizing based on the current context (`SwiftUI.AutomaticPresentationSizing`).
public struct AutomaticPresentationSizing: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticTableStyle

/// The default table style based on the current context (`SwiftUI.AutomaticTableStyle`).
public struct AutomaticTableStyle: Sendable, Equatable {
    public init() {}
}

// MARK: - AutomaticTextEditorStyle

/// The default text editor style based on the current context (`SwiftUI.AutomaticTextEditorStyle`).
public struct AutomaticTextEditorStyle: Sendable, Equatable {
    public init() {}
}

