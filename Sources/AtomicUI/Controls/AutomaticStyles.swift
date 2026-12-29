@_spi(Host) import AtomicCore

// MARK: - ControlGroupStyle

/// Properties of a control group being created (`SwiftUI.ControlGroupStyleConfiguration`).
public struct ControlGroupStyleConfiguration {
    /// The style that is drawing it.
    var styleInUse: Any.Type?
    /// A type-erased content view for the control group.
    public struct Content: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A type-erased label view for the control group (`SwiftUI.ControlGroupStyleConfiguration.Label`).
    public struct Label: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// The content of the control group.
    public let content: Content

    /// The label of the control group: nothing if it was made without one.
    public let label: Label

    public init(content: Content, label: Label = Label(EmptyView())) {
        self.content = content
        self.label = label
    }
}

/// A type that applies standard appearance and interaction behavior to all control groups within a view hierarchy (`SwiftUI.ControlGroupStyle`).
@MainActor @preconcurrency public protocol ControlGroupStyle: Sendable {
    /// A view representing the appearance of a control group.
    associatedtype Body: View
    typealias Configuration = ControlGroupStyleConfiguration

    /// Creates a view that represents the body of a control group.
    @ViewBuilder func makeBody(configuration: ControlGroupStyleConfiguration) -> Self.Body
}

/// The default control group style (`SwiftUI.AutomaticControlGroupStyle`).
public struct AutomaticControlGroupStyle: _RemoveGlobalActorIsolation, ControlGroupStyle {
    public init() {}

    public func makeBody(configuration: ControlGroupStyleConfiguration) -> AnyView {
        AnyView(configuration.content)
    }
}

nonisolated extension ControlGroupStyle where Self == AutomaticControlGroupStyle {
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

nonisolated extension View {
    /// Sets the style for control groups within this view.
    public func controlGroupStyle<S: ControlGroupStyle>(_ style: S) -> some View {
        environment(\.controlGroupStyle, style)
    }
}

// MARK: - DisclosureGroupStyle

/// The properties of a disclosure group instance (`SwiftUI.DisclosureGroupStyleConfiguration`).
public struct DisclosureGroupStyleConfiguration {
    /// A type-erased content view for the disclosure group.
    public struct Content: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// A type-erased label view for the disclosure group.
    public struct Label: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// Whether the content shows (`SwiftUI.DisclosureGroupStyleConfiguration.isExpanded`). A style changes it to open
    /// or close the group.
    @Binding public var isExpanded: Bool

    /// A view that represents the content of the disclosure group.
    public let content: Content

    /// A view that represents the label of the disclosure group.
    public let label: Label

    init(isExpanded: Binding<Bool>, content: Content, label: Label) {
        _isExpanded = isExpanded
        self.content = content
        self.label = label
    }
}

/// A type that applies standard appearance and interaction behavior to all disclosure groups within a view hierarchy (`SwiftUI.DisclosureGroupStyle`).
@MainActor @preconcurrency public protocol DisclosureGroupStyle: Sendable {
    /// A view representing the appearance of a disclosure group.
    associatedtype Body: View
    typealias Configuration = DisclosureGroupStyleConfiguration

    /// Creates a view that represents the body of a disclosure group.
    @ViewBuilder func makeBody(configuration: DisclosureGroupStyleConfiguration) -> Self.Body
}

/// The default disclosure group style (`SwiftUI.AutomaticDisclosureGroupStyle`).
public struct AutomaticDisclosureGroupStyle: _RemoveGlobalActorIsolation, DisclosureGroupStyle {
    public init() {}

    public func makeBody(configuration: DisclosureGroupStyleConfiguration) -> some View {
        _StandardDisclosure(configuration: configuration)
    }
}

/// The arrow AppKit draws in its disclosure triangles, of one size for every control size, in a box of ten points.
private struct _DisclosureArrow: Shape {
    let isDown: Bool
    let isMini: Bool

    func path(in rect: LayoutRect) -> Path {
        let reach = 3.33, depth = 1.72
        let center = LayoutPoint(x: rect.minX + (isDown ? 3.67 : 4.54), y: rect.minY + (isDown ? isMini ? 5.24 : 6.24 : 5.32))
        func point(_ along: Double, _ across: Double) -> LayoutPoint {
            isDown ? LayoutPoint(x: center.x + along, y: center.y + across)
                : LayoutPoint(x: center.x + across, y: center.y + along)
        }
        var path = Path()
        path.move(to: point(-reach, -depth))
        path.addLine(to: point(0, depth))
        path.addLine(to: point(reach, -depth))
        return path
    }
}

/// A row with a triangle and the label, which opens what is under it.
private struct _StandardDisclosure: _RemoveGlobalActorIsolation, View {
    let configuration: DisclosureGroupStyleConfiguration
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlSize) private var controlSize

    var body: some View {
        let isExpanded = configuration.$isExpanded
        VStack(alignment: .leading, spacing: 0) {
            Button {
                #if os(macOS)
                if MainActor.assumeIsolated({ _isInApp }) {
                    withAnimation(.easeInOut(duration: 0.18)) {
                        isExpanded.wrappedValue.toggle()
                    }
                } else {
                    isExpanded.wrappedValue.toggle()
                }
                #else
                isExpanded.wrappedValue.toggle()
                #endif
            } label: {
                HStack(spacing: 0) {
                    Color.clear
                        .frame(width: controlSize == .mini ? 7 : 10, height: 10)
                        .contentShape(Rectangle())
                    configuration.label
                        .padding(.leading, 1.5)
                    Spacer(minLength: 0)
                }
                .padding(.trailing, 3.5)
                .padding(.vertical, 4)
            }
            .buttonStyle(.plain)
            ._controlHoverHighlight()
            .overlay(alignment: .leading) {
                // The arrow keeps its ink in a disabled group.
                _DisclosureArrow(isDown: isExpanded.wrappedValue, isMini: controlSize == .mini)
                    .stroke(colorScheme == .dark ? Color.white : Color(white: 0, opacity: 0.25),
                            style: StrokeStyle(lineWidth: 1.45, lineCap: .round, lineJoin: .round))
                    .frame(width: 10, height: 10)
                    .allowsHitTesting(false)
            }
            ._accessibilityToggle(.disclosure, isOn: isExpanded.wrappedValue)
            if isExpanded.wrappedValue {
                VStack {
                    configuration.content
                }
                .frame(maxWidth: .infinity)
            }
        }
        ._standardSpacing()
    }
}

nonisolated extension DisclosureGroupStyle where Self == AutomaticDisclosureGroupStyle {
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

nonisolated extension View {
    /// Sets the style for disclosure groups within this view.
    public func disclosureGroupStyle<S: DisclosureGroupStyle>(_ style: S) -> some View {
        environment(\.disclosureGroupStyle, style)
    }
}

// MARK: - AutomaticFormStyle

/// The default form style based on the current context (`SwiftUI.AutomaticFormStyle`).
public struct AutomaticFormStyle: _RemoveGlobalActorIsolation, FormStyle, Equatable {
    public init() {}

    public func makeBody(configuration: FormStyleConfiguration) -> AnyView {
        ColumnsFormStyle().makeBody(configuration: configuration)
    }
}

nonisolated extension FormStyle where Self == AutomaticFormStyle {
    /// The style of the system: two columns (`SwiftUI.FormStyle.automatic`).
    public static var automatic: AutomaticFormStyle { AutomaticFormStyle() }
}

// MARK: - AutomaticLabeledContentStyle

/// The default labeled content style based on the current context (`SwiftUI.AutomaticLabeledContentStyle`).
public struct AutomaticLabeledContentStyle: _RemoveGlobalActorIsolation, LabeledContentStyle, Equatable {
    public init() {}

    public func makeBody(configuration: LabeledContentStyleConfiguration) -> some View { LabeledContent(configuration) }
}

nonisolated extension LabeledContentStyle where Self == AutomaticLabeledContentStyle {
    /// The style of where the content is (`SwiftUI.LabeledContentStyle.automatic`).
    public static var automatic: AutomaticLabeledContentStyle { AutomaticLabeledContentStyle() }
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
public struct AutomaticTableStyle: _RemoveGlobalActorIsolation, TableStyle, Equatable {
    public init() {}

    public func makeBody(configuration: TableStyleConfiguration) -> AnyView { AnyView(EmptyView()) }
}

nonisolated extension TableStyle where Self == AutomaticTableStyle {
    public static var automatic: AutomaticTableStyle { AutomaticTableStyle() }
}

// MARK: - AutomaticTextEditorStyle

/// The default text editor style based on the current context (`SwiftUI.AutomaticTextEditorStyle`).
public struct AutomaticTextEditorStyle: Sendable, Equatable {
    public init() {}
}

