import Foundation
import AtomicCore

#if !canImport(Darwin)
public final class NSItemProvider: @unchecked Sendable {
    public init() {}
}
#endif

// MARK: - Accessibility Rotor Content Extensions

/// Optional accessibility rotor content (`SwiftUI.AccessibilityOptionalRotorContent`).
public struct AccessibilityOptionalRotorContent<ID: Hashable>: _AccessibilityRotorContentProtocol {
    public var entry: AccessibilityRotorEntry<ID>?

    public init(entry: AccessibilityRotorEntry<ID>?) {
        self.entry = entry
    }
}
extension AccessibilityOptionalRotorContent: Sendable where ID: Sendable {}

/// Tuple accessibility rotor content (`SwiftUI.AccessibilityTupleRotorContent`).
public struct AccessibilityTupleRotorContent<ID: Hashable>: _AccessibilityRotorContentProtocol {
    public var first: AccessibilityRotorEntry<ID>
    public var second: AccessibilityRotorEntry<ID>

    public init(first: AccessibilityRotorEntry<ID>, second: AccessibilityRotorEntry<ID>) {
        self.first = first
        self.second = second
    }
}
extension AccessibilityTupleRotorContent: Sendable where ID: Sendable {}

// MARK: - Actions & Layout Provider

/// Container for action handlers (`SwiftUI.Actions`).
public struct Actions: Sendable {
    public var allActions: [String: @Sendable () -> Void]

    public init(allActions: [String: @Sendable () -> Void] = [:]) {
        self.allActions = allActions
    }
}

/// Layout provider with alignment (`SwiftUI.AligningContentProviderLayout`).
public struct AligningContentProviderLayout: Sendable {
    public var alignment: Alignment

    public init(alignment: Alignment = .center) {
        self.alignment = alignment
    }
}

/// Base storage for compositor content (`SwiftUI.AnyCompositorContentStorageBase`).
open class AnyCompositorContentStorageBase: @unchecked Sendable {
    public let id: UUID

    public init(id: UUID = UUID()) {
        self.id = id
    }
}

// MARK: - Attributes & Cache

/// Container of view attributes (`SwiftUI.Attributes`).
public struct Attributes: Sendable {
    public var count: Int

    public init(count: Int = 0) {
        self.count = count
    }
}

/// Cache container (`SwiftUI.Cache`).
public struct Cache: Sendable {
    public var isEmpty: Bool

    public init(isEmpty: Bool = true) {
        self.isEmpty = isEmpty
    }
}

// MARK: - Trait Keys (SwiftUI & SwiftUICore)

/// Trait key for clipping list row background (`SwiftUI.ClipsListRowBackgroundTraitKey`).
public struct ClipsListRowBackgroundTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for container backgrounds (`SwiftUI.ContainerBackgroundTraitKey`).
public struct ContainerBackgroundTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for collapsible elements (`SwiftUI.IsCollapsibleTraitKey`).
public struct IsCollapsibleTraitKey: Sendable {
    public static var defaultValue: Bool { true }
}

/// Trait key for disabling delete (`SwiftUI.IsDeleteDisabledTraitKey`).
public struct IsDeleteDisabledTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for disabling move (`SwiftUI.IsMoveDisabledTraitKey`).
public struct IsMoveDisabledTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for enabling selection (`SwiftUI.IsSelectionEnabledTraitKey`).
public struct IsSelectionEnabledTraitKey: Sendable {
    public static var defaultValue: Bool { true }
}

/// Trait key for item providers (`SwiftUI.ItemProviderTraitKey`).
public struct ItemProviderTraitKey: Sendable {
    public static var defaultValue: NSItemProvider? { nil }
}

/// Trait key for keyboard shortcut picker options (`SwiftUI.KeyboardShortcutPickerOptionTraitKey`).
public struct KeyboardShortcutPickerOptionTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for list item tint (`SwiftUI.ListItemTintTraitKey`).
public struct ListItemTintTraitKey: Sendable {
    public static var defaultValue: ListItemTint? { nil }
}

/// Trait key for list row background (`SwiftUI.ListRowBackgroundTraitKey`).
public struct ListRowBackgroundTraitKey: Sendable {
    public static var defaultValue: AnyView? { nil }
}

/// Trait key for list row insets (`SwiftUI.ListRowInsetsTraitKey`).
public struct ListRowInsetsTraitKey: Sendable {
    public static var defaultValue: EdgeInsets? { nil }
}

/// Trait key for list row platter color (`SwiftUI.ListRowPlatterColorTraitKey`).
public struct ListRowPlatterColorTraitKey: Sendable {
    public static var defaultValue: Color? { nil }
}

/// Trait key for list section spacing (`SwiftUI.ListSectionSpacingTraitKey`).
public struct ListSectionSpacingTraitKey: Sendable {
    public static var defaultValue: ListSectionSpacing? { nil }
}

/// Trait key for extra wide primary column (`SwiftUI.NavigationSplitViewExtraWidePrimaryColumnTraitKey`).
public struct NavigationSplitViewExtraWidePrimaryColumnTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for opaque split view background (`SwiftUI.NavigationSplitViewOpaqueBackgroundTraitKey`).
public struct NavigationSplitViewOpaqueBackgroundTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for on-delete action (`SwiftUI.OnDeleteTraitKey`).
public struct OnDeleteTraitKey: Sendable {
    public static var defaultValue: ((IndexSet) -> Void)? { nil }
}

/// Trait key for on-move clip background (`SwiftUI.OnMoveClipBackgroundTraitKey`).
public struct OnMoveClipBackgroundTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for on-move action (`SwiftUI.OnMoveTraitKey`).
public struct OnMoveTraitKey: Sendable {
    public static var defaultValue: ((IndexSet, Int) -> Void)? { nil }
}

/// Trait key for preview context (`SwiftUI.PreviewContextTraitKey`).
public struct PreviewContextTraitKey: Sendable {
    public static var defaultValue: Any? { nil }
}

/// Trait key for preview device (`SwiftUI.PreviewDeviceTraitKey`).
public struct PreviewDeviceTraitKey: Sendable {
    public static var defaultValue: PreviewDevice? { nil }
}

/// Trait key for preview display name (`SwiftUI.PreviewDisplayNameTraitKey`).
public struct PreviewDisplayNameTraitKey: Sendable {
    public static var defaultValue: String? { nil }
}

/// Trait key for preview interface orientation (`SwiftUI.PreviewInterfaceOrientationTraitKey`).
public struct PreviewInterfaceOrientationTraitKey: Sendable {
    public static var defaultValue: InterfaceOrientation? { nil }
}

/// Trait key for preview layout (`SwiftUI.PreviewLayoutTraitKey`).
public struct PreviewLayoutTraitKey: Sendable {
    public static var defaultValue: Any? { nil }
}

/// Trait key for auto-expanding outline trees (`SwiftUI.ShouldExpandAllTraitKey`).
public struct ShouldExpandAllTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for TouchBar customization label (`SwiftUI.TouchBarCustomizationLabelTraitKey`).
public struct TouchBarCustomizationLabelTraitKey: Sendable {
    public static var defaultValue: String? { nil }
}

/// Trait key for TouchBar item presence (`SwiftUI.TouchBarItemPresenceTraitKey`).
public struct TouchBarItemPresenceTraitKey: Sendable {
    public static var defaultValue: Bool { true }
}

/// Trait key for TouchBar item principal (`SwiftUI.TouchBarItemPrincipalTraitKey`).
public struct TouchBarItemPrincipalTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

/// Trait key for compact section spacing (`SwiftUI.UseCompactSectionSpacingTraitKey`).
public struct UseCompactSectionSpacingTraitKey: Sendable {
    public static var defaultValue: Bool { false }
}

// MARK: - CodableRepresentation

/// Codable data representation (`SwiftUI.CodableRepresentation`).
public struct CodableRepresentation: Sendable {
    public var data: Data

    public init(data: Data) {
        self.data = data
    }
}

// MARK: - ContentOffset & Description

/// Content scroll offset (`SwiftUI.ContentOffset`).
public struct ContentOffset: Sendable, Hashable {
    public var x: Double
    public var y: Double

    public init(x: Double = 0, y: Double = 0) {
        self.x = x
        self.y = y
    }

    public static var zero: ContentOffset {
        ContentOffset(x: 0, y: 0)
    }
}

/// Current value label wrapper (`SwiftUI.CurrentValueLabel`).
public struct CurrentValueLabel: View, Sendable {
    public var title: String

    public init(title: String) {
        self.title = title
    }

    public var body: some View {
        Text(title)
    }
}

/// Text description wrapper (`SwiftUI.Description`).
public struct Description: Sendable, Hashable {
    public var text: String

    public init(text: String) {
        self.text = text
    }
}

/// Direction enum (`SwiftUI.Direction`).
public enum Direction: Sendable, Hashable {
    case forward
    case backward
    case up
    case down
    case left
    case right
}

/// Element container (`SwiftUI.Element`).
public struct Element: Sendable, Hashable {
    public var identifier: String

    public init(identifier: String) {
        self.identifier = identifier
    }
}
