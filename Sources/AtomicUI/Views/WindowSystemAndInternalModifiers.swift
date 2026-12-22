import Foundation
import AtomicCore

// MARK: - Window Layout, Level, and Roles
/// The root layout container of a window (`SwiftUI.WindowLayoutRoot`).
public struct WindowLayoutRoot: View {
    public init() {}

    public var body: some View {
        EmptyView()
    }
}

/// The depth level of a window (`SwiftUI.WindowLevel`).
public struct WindowLevel: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let normal = WindowLevel(rawValue: 0)
    public static let floating = WindowLevel(rawValue: 1)
    public static let modalPanel = WindowLevel(rawValue: 2)
    public static let desktop = WindowLevel(rawValue: 3)
}

/// The role of a window within the window manager (`SwiftUI.WindowManagerRole`).
public struct WindowManagerRole: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = WindowManagerRole(rawValue: 0)
    public static let principal = WindowManagerRole(rawValue: 1)
    public static let associated = WindowManagerRole(rawValue: 2)
}

/// A proxy value representing a window instance (`SwiftUI.WindowProxy`).
public struct WindowProxy: Sendable {
    public init() {}
}

// MARK: - Window Resizability, Visibility, and Toggles
/// The resizability behavior of a window (`SwiftUI.WindowResizability`).
public struct WindowResizability: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = WindowResizability(rawValue: 0)
    public static let contentSize = WindowResizability(rawValue: 1)
    public static let contentMinSize = WindowResizability(rawValue: 2)
}

/// Full screen visibility options for the window toolbar (`SwiftUI.WindowToolbarFullScreenVisibility`).
public struct WindowToolbarFullScreenVisibility: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = WindowToolbarFullScreenVisibility(rawValue: 0)
    public static let onHover = WindowToolbarFullScreenVisibility(rawValue: 1)
    public static let alwaysVisible = WindowToolbarFullScreenVisibility(rawValue: 2)
}

/// A control that toggles the visibility of a window (`SwiftUI.WindowVisibilityToggle`).
public struct WindowVisibilityToggle: View {
    public init() {}

    public var body: some View {
        Button(action: {}) {
            DefaultWindowVisibilityToggleLabel()
        }
    }
}

// MARK: - World Alignment, Tracking Limitation, and Writing Tools
/// Alignment behavior of the coordinate system in a 3D world (`SwiftUI.WorldAlignmentBehavior`).
public struct WorldAlignmentBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = WorldAlignmentBehavior(rawValue: 0)
    public static let gravity = WorldAlignmentBehavior(rawValue: 1)
}

/// Limitations in world tracking tracking capabilities (`SwiftUI.WorldTrackingLimitation`).
public struct WorldTrackingLimitation: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let none = WorldTrackingLimitation(rawValue: 0)
    public static let insufficientFeatures = WorldTrackingLimitation(rawValue: 1)
}

/// Behavior options for Apple Intelligence and Writing Tools (`SwiftUI.WritingToolsBehavior`).
public struct WritingToolsBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let `default` = WritingToolsBehavior(rawValue: 0)
    public static let complete = WritingToolsBehavior(rawValue: 1)
    public static let limited = WritingToolsBehavior(rawValue: 2)
}

// MARK: - Accessibility Modifiers and Rotor Entries
private struct _AccessibilityIgnoresInvertColorsKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    public var _accessibilityIgnoresInvertColors: Bool {
        get { self[_AccessibilityIgnoresInvertColorsKey.self] }
        set { self[_AccessibilityIgnoresInvertColorsKey.self] = newValue }
    }
}

/// A view modifier that configures whether an element ignores inverted colors (`SwiftUI._AccessibilityIgnoresInvertColorsViewModifier`).
public struct _AccessibilityIgnoresInvertColorsViewModifier: ViewModifier, Sendable {
    public var active: Bool

    public init(active: Bool) {
        self.active = active
    }

    public func body(content: Content) -> some View {
        content.environment(\._accessibilityIgnoresInvertColors, active)
    }
}

/// Input parameters provided to accessibility rotor entries (`SwiftUI._AccessibilityRotorEntryInputs`).
public struct _AccessibilityRotorEntryInputs: Sendable {
    public init() {}
}

/// Output parameters returned from accessibility rotor entries (`SwiftUI._AccessibilityRotorEntryOutputs`).
public struct _AccessibilityRotorEntryOutputs: Sendable {
    public init() {}
}

// MARK: - Aligning Content Provider, ScrollView Key, and Disclosure Indicator
/// Provider for aligning child content (`SwiftUI._AligningContentProvider`).
public struct _AligningContentProvider: Sendable {
    public var alignment: Alignment

    public init(alignment: Alignment = .center) {
        self.alignment = alignment
    }
}

/// Environment key for identifying a contained scroll view (`SwiftUI._ContainedScrollViewKey`).
public struct _ContainedScrollViewKey: EnvironmentKey {
    public static let defaultValue: String? = nil
}

/// An indicator displayed for collapsible or disclosure content (`SwiftUI._DisclosureIndicator`).
public struct _DisclosureIndicator: View {
    public var isExpanded: Bool

    public init(isExpanded: Bool) {
        self.isExpanded = isExpanded
    }

    public var body: some View {
        Image(systemName: isExpanded ? "chevron.down" : "chevron.forward")
    }
}

// MARK: - Symbol Effect Modifiers
/// A view modifier that applies a conditional symbol effect (`SwiftUI._ConditionalSymbolEffectModifier`).
public struct _ConditionalSymbolEffectModifier: ViewModifier, Sendable {
    public var isActive: Bool

    public init(isActive: Bool) {
        self.isActive = isActive
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier that applies a discrete symbol effect (`SwiftUI._DiscreteSymbolEffectModifier`).
public struct _DiscreteSymbolEffectModifier: ViewModifier, Sendable {
    public var triggerCount: Int

    public init(triggerCount: Int) {
        self.triggerCount = triggerCount
    }

    public func body(content: Content) -> some View {
        content
    }
}

// MARK: - Scene and Event System Types
/// An empty scene placeholder (`SwiftUI._EmptyScene`).
public struct _EmptyScene: Scene {
    public init() {}

    public var body: Never {
        fatalError("_EmptyScene.body cannot evaluate directly")
    }
}

/// Direction flags for input events (`SwiftUI._EventDirections`).
public struct _EventDirections: OptionSet, Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let left = _EventDirections(rawValue: 1 << 0)
    public static let right = _EventDirections(rawValue: 1 << 1)
    public static let up = _EventDirections(rawValue: 1 << 2)
    public static let down = _EventDirections(rawValue: 1 << 3)
}

/// An effect flipping views for right-to-left layout direction (`SwiftUI._FlipForRTLEffect`).
public struct _FlipForRTLEffect: Sendable, Hashable {
    public var isRTL: Bool

    public init(isRTL: Bool) {
        self.isRTL = isRTL
    }
}

/// A focus system coordinator (`SwiftUI._FocusSystem`).
public struct _FocusSystem: Sendable {
    public init() {}
}

// MARK: - Grid Alignment, Anchor, and Cell Size Modifiers
/// A view modifier specifying alignment within a grid cell (`SwiftUI._GridAlignmentModifier`).
public struct _GridAlignmentModifier: ViewModifier, Sendable {
    public var alignment: Alignment

    public init(alignment: Alignment) {
        self.alignment = alignment
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier specifying the anchor of a grid cell (`SwiftUI._GridAnchorModifier`).
public struct _GridAnchorModifier: ViewModifier, Sendable {
    public var anchor: UnitPoint

    public init(anchor: UnitPoint) {
        self.anchor = anchor
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier specifying explicit grid cell size (`SwiftUI._GridCellSizeModifier`).
public struct _GridCellSizeModifier: ViewModifier, Sendable {
    public var size: CGSize

    public init(size: CGSize) {
        self.size = size
    }

    public func body(content: Content) -> some View {
        content
    }
}
