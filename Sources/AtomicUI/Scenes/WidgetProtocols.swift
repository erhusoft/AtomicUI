import Foundation
import AtomicCore

// MARK: - _LimitedAvailabilityWidgetMarker

/// A marker for widgets with limited platform availability (`SwiftUI._LimitedAvailabilityWidgetMarker`).
public protocol _LimitedAvailabilityWidgetMarker {}

// MARK: - _WidgetInputs & _WidgetOutputs

/// Inputs passed during widget evaluation (`SwiftUI._WidgetInputs`).
public struct _WidgetInputs: Sendable {
    public init() {}
}

/// Outputs produced by widget evaluation (`SwiftUI._WidgetOutputs`).
public struct _WidgetOutputs: Sendable {
    public init() {}
}

// MARK: - WidgetConfiguration Protocol

/// The configuration and content of a widget (`SwiftUI.WidgetConfiguration`).
@MainActor @preconcurrency public protocol WidgetConfiguration {
    associatedtype ConfigurationBody: WidgetConfiguration
    var configurationBody: Self.ConfigurationBody { get }
}

public struct _EmptyWidgetConfigurationBody: _RemoveGlobalActorIsolation, WidgetConfiguration {
    public var configurationBody: _EmptyWidgetConfigurationBody {
        self
    }
}

// MARK: - EmptyWidgetConfiguration

/// An empty widget configuration (`SwiftUI.EmptyWidgetConfiguration`).
public struct EmptyWidgetConfiguration: _RemoveGlobalActorIsolation, WidgetConfiguration, Sendable {
    public init() {}

    public var configurationBody: _EmptyWidgetConfigurationBody {
        _EmptyWidgetConfigurationBody()
    }
}

// MARK: - Widget Protocol

/// A component that presents lightweight information on platform surfaces (`SwiftUI.Widget`).
@MainActor @preconcurrency public protocol Widget {
    associatedtype Body: WidgetConfiguration
    @MainActor var body: Self.Body { get }
}

// MARK: - WidgetBundle Protocol & WidgetBundleBuilder

/// A container that combines multiple widgets (`SwiftUI.WidgetBundle`).
@MainActor @preconcurrency public protocol WidgetBundle {
    associatedtype Body: Widget
    @WidgetBundleBuilder var body: Self.Body { get }
}

/// A result builder that constructs widget hierarchies (`SwiftUI.WidgetBundleBuilder`).
@resultBuilder
public struct WidgetBundleBuilder {
    public static func buildBlock<W: Widget>(_ widget: W) -> W {
        widget
    }

    /// Two widgets or more, any number of them, as in Apple's.
    @_disfavoredOverload
    public static func buildBlock<each W: Widget>(_ widget: repeat each W) -> _TupleWidget<(repeat each W)> {
        _TupleWidget(value: (repeat each widget))
    }

    public static func buildOptional<W: Widget>(_ widget: W?) -> _TupleWidget<W?> {
        _TupleWidget(value: widget)
    }

    public static func buildEither<W: Widget>(first widget: W) -> _TupleWidget<W> {
        _TupleWidget(value: widget)
    }

    public static func buildEither<W: Widget>(second widget: W) -> _TupleWidget<W> {
        _TupleWidget(value: widget)
    }
}

/// A widget that combines multiple widgets into a tuple.
public struct _TupleWidget<T>: _RemoveGlobalActorIsolation, Widget, @unchecked Sendable {
    public let value: T

    public init(value: T) {
        self.value = value
    }

    public var body: EmptyWidgetConfiguration {
        EmptyWidgetConfiguration()
    }
}
