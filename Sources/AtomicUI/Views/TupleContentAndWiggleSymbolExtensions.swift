import Foundation
import AtomicCore

// MARK: - Tuple Containers for Commands, Toolbar, Widgets, and Scenes

/// Tuple commands wrapper (`SwiftUI.TupleCommandContent`).
public struct TupleCommandContent<T>: _RemoveGlobalActorIsolation, Commands {
    public var value: T

    public init(_ value: T) {
        self.value = value
    }

    public var body: some Commands {
        EmptyCommands()
    }
}
extension TupleCommandContent: Sendable where T: Sendable {}

/// Tuple toolbar content wrapper (`SwiftUI.TupleToolbarContent`).
public struct TupleToolbarContent<T>: ToolbarContent {
    nonisolated(unsafe) public var value: T

    nonisolated public init(_ value: T) {
        self.value = value
    }

    public var body: Never { fatalError() }

    nonisolated private var contents: [any ToolbarContent] {
        if let content = value as? any ToolbarContent { return [content] }
        return Mirror(reflecting: value).children.compactMap { $0.value as? any ToolbarContent }
    }

    nonisolated public func _entries() -> [_ToolbarEntry]? {
        let entries = contents.map { $0._entries() }
        return entries.contains { $0 == nil } ? nil : entries.flatMap { $0 ?? [] }
    }

    nonisolated public func _entriesView() -> AnyView {
        let views = contents.map { $0._entriesView() }
        return AnyView(ZStack { ForEach(views.indices, id: \.self) { views[$0] } })
    }
}

/// Tuple widget wrapper (`SwiftUI.TupleWidget`).
public struct TupleWidget<T>: _RemoveGlobalActorIsolation, Widget {
    public var value: T

    public init(_ value: T) {
        self.value = value
    }

    public var body: some WidgetConfiguration {
        EmptyWidgetConfiguration()
    }
}
extension TupleWidget: Sendable where T: Sendable {}

/// Tuple widget configuration wrapper (`SwiftUI.TupleWidgetConfiguration`).
public struct TupleWidgetConfiguration<T>: _RemoveGlobalActorIsolation, WidgetConfiguration {
    public var value: T

    public init(_ value: T) {
        self.value = value
    }

    public var configurationBody: EmptyWidgetConfiguration {
        EmptyWidgetConfiguration()
    }
}
extension TupleWidgetConfiguration: Sendable where T: Sendable {}

/// Tuple scene wrapper (`SwiftUI._TupleScene`).
public struct _TupleScene<T>: Scene {
    public var value: T

    public init(_ value: T) {
        self.value = value
    }

    public var body: some Scene {
        EmptyScene()
    }
}
extension _TupleScene: Sendable where T: Sendable {}

// MARK: - Trait Keys & Threshold

/// Trait key for type-select equivalent strings (`SwiftUI.TypeSelectEquivalentKey`).
public struct TypeSelectEquivalentKey: Sendable {
    public static var defaultValue: String? { nil }
}

/// Symbol effect for wiggle animations (`Symbols.WiggleSymbolEffect`).
public struct WiggleSymbolEffect: Sendable, Hashable {
    public var angle: Angle

    public init(angle: Angle = .degrees(15)) {
        self.angle = angle
    }

    public func custom(angle: Angle) -> WiggleSymbolEffect {
        WiggleSymbolEffect(angle: angle)
    }
}
