import Foundation
import AtomicCore

// MARK: - AttributedTextSelection
/// A range selection within attributed text (`SwiftUI.AttributedTextSelection`).
public struct AttributedTextSelection: Sendable, Hashable {
    public var range: Range<Int>

    public init(range: Range<Int>) {
        self.range = range
    }
}

// MARK: - GlassButtonStyle and GlassProminentButtonStyle
/// A button style that displays a button with a translucent glass appearance (`SwiftUI.GlassButtonStyle`).
public struct GlassButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.7 : 1.0)
    }
}

/// A prominent button style that displays a button with a translucent glass appearance (`SwiftUI.GlassProminentButtonStyle`).
public struct GlassProminentButtonStyle: ButtonStyle {
    public init() {}

    public func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label
            .opacity(configuration.isPressed ? 0.8 : 1.0)
    }
}

public extension ButtonStyle where Self == GlassButtonStyle {
    static var glass: GlassButtonStyle { GlassButtonStyle() }
}

public extension ButtonStyle where Self == GlassProminentButtonStyle {
    static var glassProminent: GlassProminentButtonStyle { GlassProminentButtonStyle() }
}

// MARK: - GridLayout
/// A container layout that arranges child views in a two-dimensional grid (`SwiftUI.GridLayout`).
public struct GridLayout: Layout, Sendable {
    public var horizontalSpacing: Double?
    public var verticalSpacing: Double?

    public init(horizontalSpacing: Double? = nil, verticalSpacing: Double? = nil) {
        self.horizontalSpacing = horizontalSpacing
        self.verticalSpacing = verticalSpacing
    }

    public func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout ()) -> LayoutSize {
        let w = proposal.width ?? 0
        let h = proposal.height ?? 0
        return LayoutSize(width: w, height: h)
    }

    public func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout ()) {
        for subview in subviews {
            subview.place(at: bounds.origin, proposal: proposal)
        }
    }
}

// MARK: - HoverEffect types
/// A hover effect applied to interactive elements (`SwiftUI.HoverEffect`).
public struct HoverEffect: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = HoverEffect(rawValue: 0)
    public static let highlight = HoverEffect(rawValue: 1)
    public static let lift = HoverEffect(rawValue: 2)
}

/// A hover effect applied to a group of elements (`SwiftUI.GroupHoverEffect`).
public struct GroupHoverEffect: Sendable, Hashable {
    public init() {}
}

/// A hover effect that highlights the element (`SwiftUI.HighlightHoverEffect`).
public struct HighlightHoverEffect: Sendable, Hashable {
    public init() {}
}

/// A group of hover effects (`SwiftUI.HoverEffectGroup`).
public struct HoverEffectGroup: Sendable, Hashable {
    public init() {}
}

/// An override for hover effect active phases (`SwiftUI.HoverEffectPhaseOverride`).
public struct HoverEffectPhaseOverride: Sendable, Hashable {
    public var isActive: Bool

    public init(isActive: Bool = true) {
        self.isActive = isActive
    }
}

// MARK: - HSplitView
/// A view that arranges its children horizontally with a split divider (`SwiftUI.HSplitView`).
public struct HSplitView<Content: View>: View {
    public var content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        Group(subviews: content) { subviews in
            HStack(spacing: 0) {
                ForEach(Array(subviews.enumerated()), id: \.offset) { index, subview in
                    if index > 0 {
                        Divider()
                    }
                    subview
                }
            }
        }
    }
}

// MARK: - HandGestureShortcut
/// A shortcut triggered by a hand gesture (`SwiftUI.HandGestureShortcut`).
public struct HandGestureShortcut: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let primaryAction = HandGestureShortcut(rawValue: 1)
}

// MARK: - HelpLink
/// A control that links to contextual help content (`SwiftUI.HelpLink`).
public struct HelpLink<Label: View>: View {
    public var label: Label
    private let action: () -> Void
    @Environment(\.colorScheme) private var colorScheme

    public init(@ViewBuilder label: () -> Label) {
        self.label = label()
        self.action = {}
    }

    public init(action: @escaping () -> Void) where Label == EmptyView {
        self.label = EmptyView()
        self.action = action
    }

    public var body: some View {
        if Label.self == EmptyView.self {
            let dark = colorScheme == .dark
            Button(action: action) {
                ZStack {
                    Circle()
                        .fill(dark ? Color(white: 1, opacity: 0.22) : Color.white)
                    Circle()
                        .stroke(dark ? Color(white: 1, opacity: 0.16) : Color(white: 0, opacity: 0.16), lineWidth: 1)
                    Text("?")
                        .font(.system(size: 13))
                }
                .frame(width: 20, height: 20)
            }
            .buttonStyle(.plain)
        } else {
            Button(action: action) {
                label
            }
        }
    }
}

// MARK: - Immersion types
/// Context information passed when the immersion state changes (`SwiftUI.ImmersionChangeContext`).
public struct ImmersionChangeContext: Sendable {
    public var targetImmersionLevel: Double

    public init(targetImmersionLevel: Double = 1.0) {
        self.targetImmersionLevel = targetImmersionLevel
    }
}

/// Brightness of immersive content (`SwiftUI.ImmersiveContentBrightness`).
public struct ImmersiveContentBrightness: Sendable, Hashable {
    public var amount: Double

    public init(amount: Double) {
        self.amount = amount
    }

    public static let automatic = ImmersiveContentBrightness(amount: 1.0)
}

/// Behavior of the immersive environment (`SwiftUI.ImmersiveEnvironmentBehavior`).
public struct ImmersiveEnvironmentBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = ImmersiveEnvironmentBehavior(rawValue: 0)
}

/// The content rendered within an immersive space view (`SwiftUI.ImmersiveSpaceViewContent`).
public struct ImmersiveSpaceViewContent: Sendable, Hashable {
    public var id: String

    public init(id: String) {
        self.id = id
    }
}

// MARK: - IndexedIdentifierCollection
/// An indexed collection of unique identifiers (`SwiftUI.IndexedIdentifierCollection`).
public struct IndexedIdentifierCollection<Element: Hashable & Sendable>: RandomAccessCollection, Sendable {
    public typealias Index = Int

    public var elements: [Element]

    public init(_ elements: [Element] = []) {
        self.elements = elements
    }

    public var startIndex: Int { elements.startIndex }
    public var endIndex: Int { elements.endIndex }

    public subscript(position: Int) -> Element {
        elements[position]
    }
}

// MARK: - InterfaceOrientation
/// The orientation of the user interface (`SwiftUI.InterfaceOrientation`).
public enum InterfaceOrientation: Sendable, Hashable {
    case portrait
    case portraitUpsideDown
    case landscapeLeft
    case landscapeRight

    public var isPortrait: Bool {
        self == .portrait || self == .portraitUpsideDown
    }

    public var isLandscape: Bool {
        self == .landscapeLeft || self == .landscapeRight
    }
}

// MARK: - ItemProviderTableRowModifier
/// A table row modifier that provides items for dragging or sharing (`SwiftUI.ItemProviderTableRowModifier`).
public struct ItemProviderTableRowModifier: _TableRowContentModifier, Sendable {
    public typealias Content = TableRow<AnyIdentifiable>
    public typealias Body = TableRow<AnyIdentifiable>

    public init() {}

    public func body(content: TableRow<AnyIdentifiable>) -> TableRow<AnyIdentifiable> {
        content
    }
}

public struct AnyIdentifiable: Identifiable, @unchecked Sendable {
    public let id: AnyHashable

    public init(id: AnyHashable) {
        self.id = id
    }
}

// MARK: - KeyEquivalent
/// A key representation used in keyboard shortcuts (`SwiftUI.KeyEquivalent`).
public struct KeyEquivalent: Sendable, Hashable, ExpressibleByExtendedGraphemeClusterLiteral {
    public var character: Character

    public init(extendedGraphemeClusterLiteral: Character) {
        self.character = extendedGraphemeClusterLiteral
    }

    public init(_ character: Character) {
        self.character = character
    }

    public static let escape = KeyEquivalent("\u{1b}")
    public static let `return` = KeyEquivalent("\r")
    public static let tab = KeyEquivalent("\t")
    public static let space = KeyEquivalent(" ")
    public static let delete = KeyEquivalent("\u{7f}")
    public static let leftArrow = KeyEquivalent("\u{f702}")
    public static let rightArrow = KeyEquivalent("\u{f703}")
    public static let upArrow = KeyEquivalent("\u{f700}")
    public static let downArrow = KeyEquivalent("\u{f701}")
    public static let deleteForward = KeyEquivalent("\u{f728}")
    public static let home = KeyEquivalent("\u{f729}")
    public static let end = KeyEquivalent("\u{f72b}")
    public static let pageUp = KeyEquivalent("\u{f72c}")
    public static let pageDown = KeyEquivalent("\u{f72d}")
    public static let clear = KeyEquivalent("\u{f739}")
}
