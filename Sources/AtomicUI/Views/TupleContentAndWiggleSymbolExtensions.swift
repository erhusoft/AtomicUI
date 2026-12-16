import Foundation
import AtomicCore

// MARK: - Tuple Containers for Commands, Toolbar, Widgets, and Scenes

/// Tuple commands wrapper (`SwiftUI.TupleCommandContent`).
public struct TupleCommandContent<T>: Commands {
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
    public var value: T

    public init(_ value: T) {
        self.value = value
    }

    public var toolbarBody: _EmptyToolbarContent {
        _EmptyToolbarContent()
    }
}
extension TupleToolbarContent: Sendable where T: Sendable {}

/// Tuple widget wrapper (`SwiftUI.TupleWidget`).
public struct TupleWidget<T>: Widget {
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
public struct TupleWidgetConfiguration<T>: WidgetConfiguration {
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

/// Tuple tab content wrapper (`SwiftUI._TupleTabContent`).
public struct _TupleTabContent<T>: TabContent {
    public var value: T

    public init(_ value: T) {
        self.value = value
    }
}
extension _TupleTabContent: Sendable where T: Sendable {}

// MARK: - Trait Keys & Threshold

/// Trait key for type-select equivalent strings (`SwiftUI.TypeSelectEquivalentKey`).
public struct TypeSelectEquivalentKey: Sendable {
    public static var defaultValue: String? { nil }
}

/// Threshold configuration for scroll transitions (`SwiftUI.ScrollTransitionConfiguration.Threshold`).
extension ScrollTransitionConfiguration {
    public struct Threshold: Sendable, Hashable {
        public var ratio: Double

        public init(ratio: Double = 0) {
            self.ratio = ratio
        }

        public static let visible = Threshold(ratio: 0)
        public static let fullyVisible = Threshold(ratio: 1)
    }

    public func threshold(_ threshold: Threshold) -> ScrollTransitionConfiguration {
        self
    }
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
