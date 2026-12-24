import Foundation
import AtomicCore

// MARK: - Window Layout, Level, and Roles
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

/// When a toolbar shows while its window fills the screen (`SwiftUI.WindowToolbarFullScreenVisibility`).
public struct WindowToolbarFullScreenVisibility: Sendable, Hashable {
    private enum Kind { case automatic, visible, onHover }
    private let kind: Kind

    /// As the system does with every window, which shows it always.
    public static let automatic = WindowToolbarFullScreenVisibility(kind: .automatic)
    public static let visible = WindowToolbarFullScreenVisibility(kind: .visible)
    /// Only with the pointer at the top of the screen.
    public static let onHover = WindowToolbarFullScreenVisibility(kind: .onHover)
}

/// A command that opens the window with a name, or closes it when it is open (`SwiftUI.WindowVisibilityToggle`). It has
/// the title of the window, and those of a group are only opened.
public struct WindowVisibilityToggle<Label: View>: _RemoveGlobalActorIsolation, View {
    private let windowID: String
    private let label: (String) -> Label
    @State private var changes = 0

    public init(windowID: String) where Label == DefaultWindowVisibilityToggleLabel {
        self.windowID = windowID
        label = { DefaultWindowVisibilityToggleLabel(title: $0) }
    }

    public var body: some View {
        _ = changes
        #if os(macOS)
        let found = _SceneRegistry.shared.toggle(forID: windowID)
        return Button { found?.action() } label: { label(found?.title ?? "Show Window") }
            .disabled(found == nil)
            .onReceive(_SceneRegistry.changes) { changes += 1 }
        #else
        return Button {} label: { label("Show Window") }.disabled(true)
        #endif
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

    public static let automatic = WritingToolsBehavior(rawValue: 0)
    public static let `default` = automatic
    public static let disabled = WritingToolsBehavior(rawValue: 3)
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
public struct _AccessibilityIgnoresInvertColorsViewModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var active: Bool

    public init(active: Bool) {
        self.active = active
    }

    public func body(content: Content) -> some View {
        content.environment(\._accessibilityIgnoresInvertColors, active)
    }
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
public struct _DisclosureIndicator: _RemoveGlobalActorIsolation, View {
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
public struct _ConditionalSymbolEffectModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var isActive: Bool

    public init(isActive: Bool) {
        self.isActive = isActive
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier that applies a discrete symbol effect (`SwiftUI._DiscreteSymbolEffectModifier`).
public struct _DiscreteSymbolEffectModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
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
public struct _GridAlignmentModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var alignment: Alignment

    public init(alignment: Alignment) {
        self.alignment = alignment
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier specifying the anchor of a grid cell (`SwiftUI._GridAnchorModifier`).
public struct _GridAnchorModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var anchor: UnitPoint

    public init(anchor: UnitPoint) {
        self.anchor = anchor
    }

    public func body(content: Content) -> some View {
        content
    }
}

/// A view modifier specifying explicit grid cell size (`SwiftUI._GridCellSizeModifier`).
public struct _GridCellSizeModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public var size: CGSize

    public init(size: CGSize) {
        self.size = size
    }

    public func body(content: Content) -> some View {
        content
    }
}
