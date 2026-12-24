import Foundation
@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
#endif

// MARK: - LimitedAvailability Family

/// Base storage class for configuration with limited platform availability (`SwiftUI.LimitedAvailabilityConfigurationBase`).
open class LimitedAvailabilityConfigurationBase: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

/// Base storage class for print content with limited platform availability (`SwiftUI.LimitedAvailabilityPrintContentStorageBase`).
open class LimitedAvailabilityPrintContentStorageBase: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

/// Base storage class for scenes with limited platform availability (`SwiftUI.LimitedAvailabilitySceneStorageBase`).
open class LimitedAvailabilitySceneStorageBase: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

/// Scene with limited platform availability (`SwiftUI.LimitedAvailabilityScene`).
public struct LimitedAvailabilityScene: Scene, _LimitedAvailabilitySceneMarker, Sendable {
    public var storage: LimitedAvailabilitySceneStorageBase

    public init(storage: LimitedAvailabilitySceneStorageBase = LimitedAvailabilitySceneStorageBase()) {
        self.storage = storage
    }

    public var body: some Scene {
        EmptyScene()
    }
}

/// Base storage class for table columns with limited platform availability (`SwiftUI.LimitedAvailabilityTableColumnContentStorageBase`).
open class LimitedAvailabilityTableColumnContentStorageBase<TableRowValue: Identifiable, TableColumnSortComparator: SortComparator>: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

/// Table column content with limited platform availability (`SwiftUI.LimitedAvailabilityTableColumnContent`).
public struct LimitedAvailabilityTableColumnContent<TableRowValue: Identifiable, TableColumnSortComparator: SortComparator>: _RemoveGlobalActorIsolation, TableColumnContent, Sendable {
    public typealias TableColumnBody = Never
    public let storage: LimitedAvailabilityTableColumnContentStorageBase<TableRowValue, TableColumnSortComparator>

    public init(storage: LimitedAvailabilityTableColumnContentStorageBase<TableRowValue, TableColumnSortComparator> = LimitedAvailabilityTableColumnContentStorageBase()) {
        self.storage = storage
    }
}

/// Toolbar content with limited platform availability (`SwiftUI.LimitedAvailabilityToolbarContent`).
public struct LimitedAvailabilityToolbarContent: ToolbarContent, CustomizableToolbarContent {
    nonisolated(unsafe) let content: any ToolbarContent

    nonisolated init(_ content: any ToolbarContent) { self.content = content }

    public var body: Never { fatalError() }

    nonisolated public func _entries() -> [_ToolbarEntry]? { content._entries() }
    nonisolated public func _entriesView() -> AnyView { content._entriesView() }
}

/// Widget with limited platform availability (`SwiftUI.LimitedAvailabilityWidget`).
public struct LimitedAvailabilityWidget: _RemoveGlobalActorIsolation, Widget, _LimitedAvailabilityWidgetMarker, Sendable {
    public var body: some WidgetConfiguration {
        EmptyWidgetConfiguration()
    }

    public init() {}
}

// MARK: - LineStyle & ListItemReuseIdentifierTrait

/// Extension and type wrapper for text line style (`SwiftUI.LineStyle`).
public typealias LineStyle = Text.LineStyle

/// Trait key for list item reuse identifier (`SwiftUI.ListItemReuseIdentifierTrait`).
public struct ListItemReuseIdentifierTrait: Sendable {
    public static var defaultValue: String? { nil }
}

/// Local session context (`SwiftUI.LocalSession`).
public struct LocalSession: Sendable, Hashable {
    public var id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

// MARK: - Gauge Value Labels

/// Marked value label view container (`SwiftUI.MarkedValueLabel`).
public struct MarkedValueLabel: _RemoveGlobalActorIsolation, View, Sendable {
    public var title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
    }
}

/// Maximum value label wrapper for Gauge configurations (`SwiftUI.MaximumValueLabel`).
public struct MaximumValueLabel: _RemoveGlobalActorIsolation, View, Sendable {
    public var title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
    }
}

/// Minimum value label wrapper for Gauge configurations (`SwiftUI.MinimumValueLabel`).
public struct MinimumValueLabel: _RemoveGlobalActorIsolation, View, Sendable {
    public var title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
    }
}

// MARK: - AppKit Interop Extensions & Types

#if os(macOS)
extension Color {
    /// The color of AppKit, in the light and in the dark (`SwiftUI.Color.init(nsColor:)`).
    public init(nsColor: NSColor) {
        func color(_ name: NSAppearance.Name) -> Color {
            var result = Color.clear
            NSAppearance(named: name)?.performAsCurrentDrawingAppearance { result = Color(cgColor: (nsColor.usingColorSpace(.extendedSRGB) ?? nsColor).cgColor) }
            return result
        }
        self.init(_light: color(.aqua), dark: color(.darkAqua))
    }

    @_disfavoredOverload
    public init(_ color: NSColor) {
        self.init(nsColor: color)
    }

    /// The color called `name` in the asset catalog of `bundle` (`SwiftUI.Color.init(_:bundle:)`).
    public init(_ name: String, bundle: Bundle? = nil) {
        self = NSColor(named: name, bundle: bundle).map { Color(nsColor: $0) } ?? .clear
    }
}

extension EdgeInsets {
    public init(_ nsEdgeInsets: NSDirectionalEdgeInsets) {
        self.init(top: nsEdgeInsets.top, leading: nsEdgeInsets.leading, bottom: nsEdgeInsets.bottom, trailing: nsEdgeInsets.trailing)
    }
}
#endif
