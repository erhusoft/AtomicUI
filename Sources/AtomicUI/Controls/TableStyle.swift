import AtomicCore

// MARK: - TableStyle & Configurations

/// The properties of a table instance being styled (`SwiftUI.TableStyleConfiguration`).
public struct TableStyleConfiguration: @unchecked Sendable {
    public init() {}
}

/// A type that specifies the appearance and interaction of all tables within a view hierarchy (`SwiftUI.TableStyle`).
@MainActor @preconcurrency public protocol TableStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = TableStyleConfiguration

    @ViewBuilder func makeBody(configuration: TableStyleConfiguration) -> Self.Body
}

/// A table style with bordered cells (`SwiftUI.BorderedTableStyle`).
public struct BorderedTableStyle: _RemoveGlobalActorIsolation, TableStyle {
    var alternatesRowBackgrounds = true
    public init() {}
    public init(alternatesRowBackgrounds: Bool) { self.alternatesRowBackgrounds = alternatesRowBackgrounds }
    public func makeBody(configuration: TableStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A table style with inset styling (`SwiftUI.InsetTableStyle`).
public struct InsetTableStyle: _RemoveGlobalActorIsolation, TableStyle {
    var alternatesRowBackgrounds = true
    public init() {}
    public init(alternatesRowBackgrounds: Bool) { self.alternatesRowBackgrounds = alternatesRowBackgrounds }
    public func makeBody(configuration: TableStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

nonisolated extension TableStyle where Self == BorderedTableStyle {
    public static var bordered: BorderedTableStyle { BorderedTableStyle() }
    public static func bordered(alternatesRowBackgrounds: Bool) -> BorderedTableStyle {
        BorderedTableStyle(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

nonisolated extension TableStyle where Self == InsetTableStyle {
    public static var inset: InsetTableStyle { InsetTableStyle() }
    public static func inset(alternatesRowBackgrounds: Bool) -> InsetTableStyle {
        InsetTableStyle(alternatesRowBackgrounds: alternatesRowBackgrounds)
    }
}

struct TableStyleKey: EnvironmentKey {
    static let defaultValue: any TableStyle = InsetTableStyle()
}

extension EnvironmentValues {
    public var tableStyle: any TableStyle {
        get { self[TableStyleKey.self] }
        set { self[TableStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    public func tableStyle<S: TableStyle>(_ style: S) -> some View {
        environment(\.tableStyle, style)
    }
}
