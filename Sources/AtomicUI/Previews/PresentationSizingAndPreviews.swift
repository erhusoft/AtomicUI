import AtomicCore

// MARK: - PresentationSizing Protocol & Implementations

public protocol PresentationSizing: Sendable {}

extension AutomaticPresentationSizing: PresentationSizing {}

public struct FittedPresentationSizing: PresentationSizing, Sendable, Equatable {
    public init() {}
}

public struct FormPresentationSizing: PresentationSizing, Sendable, Equatable {
    public init() {}
}

public struct PagePresentationSizing: PresentationSizing, Sendable, Equatable {
    public init() {}
}

public struct PresentationSizingContext: Sendable, Equatable {
    public init() {}
}

public struct PresentationSizingRoot: Sendable, Equatable {
    public init() {}
}

extension PresentationSizing where Self == AutomaticPresentationSizing {
    public static var automatic: AutomaticPresentationSizing { AutomaticPresentationSizing() }
}

extension PresentationSizing where Self == FittedPresentationSizing {
    public static var fitted: FittedPresentationSizing { FittedPresentationSizing() }
}

extension PresentationSizing where Self == FormPresentationSizing {
    public static var form: FormPresentationSizing { FormPresentationSizing() }
}

extension PresentationSizing where Self == PagePresentationSizing {
    public static var page: PagePresentationSizing { PagePresentationSizing() }
}

struct PresentationSizingKey: EnvironmentKey {
    static let defaultValue: any PresentationSizing = AutomaticPresentationSizing()
}

extension EnvironmentValues {
    public var presentationSizing: any PresentationSizing {
        get { self[PresentationSizingKey.self] }
        set { self[PresentationSizingKey.self] = newValue }
    }
}

extension View {
    public func presentationSizing<S: PresentationSizing>(_ sizing: S) -> some View {
        environment(\.presentationSizing, sizing)
    }
}

// MARK: - Previews & Contexts

public protocol PreviewContext: Sendable {}

public protocol PreviewContextKey {
    associatedtype Value: Sendable
    static var defaultValue: Value { get }
}

public struct PreviewModifierContent<Modifier: PreviewModifier>: View {
    public var body: AnyView {
        AnyView(EmptyView())
    }
}

public protocol PreviewModifier: Sendable {
    associatedtype Context: Sendable = Void
    associatedtype Body: View

    typealias Content = PreviewModifierContent<Self>

    @ViewBuilder func body(content: Content, context: Context) -> Self.Body
}

// MARK: - Preview Internal Types

public struct _Preview: Sendable, Equatable {
    public init() {}
}

public struct _Previewable: Sendable, Equatable {
    public init() {}
}

public final class _PreviewHost: @unchecked Sendable {
    public init() {}
}
