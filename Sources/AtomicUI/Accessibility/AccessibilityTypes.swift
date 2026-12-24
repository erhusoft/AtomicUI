import Foundation
@_spi(Host) import AtomicCore

/// A view modifier that associates accessibility information with a view.
public struct AccessibilityAttachmentModifier: _RemoveGlobalActorIsolation, ViewModifier {
    public var label: Text?
    public var value: Text?
    public var hint: Text?
    public var identifier: String?
    public var traits: AccessibilityTraits
    public var isHidden: Bool?
    public var headingLevel: AccessibilityHeadingLevel?
    public var childBehavior: AccessibilityChildBehavior?
    public var respondsToUserInteraction: Bool?
    var removedTraits: AccessibilityTraits = []
    var textContentType: AccessibilityTextContentType?
    var customContent: [_AccessibilityCustomContent] = []
    var actions: [_AccessibilityAction] = []
    var adjust: ((_ isIncrement: Bool) -> Void)?
    var sortPriority: Double?
    var inputLabels: [String] = []
    var activationPoint: _AccessibilityPoint?
    var links: [_AccessibilityLink] = []
    var rotors: [_AccessibilityRotor] = []
    var focus: _AccessibilityFocus?
    var scroll: ((Edge) -> Void)?
    var zoom: ((AccessibilityZoomGestureAction) -> Void)?
    #if canImport(Accessibility)
    var chart: _AccessibilityChart?
    #endif

    public init(
        label: Text? = nil,
        value: Text? = nil,
        hint: Text? = nil,
        identifier: String? = nil,
        traits: AccessibilityTraits = [],
        isHidden: Bool? = nil,
        headingLevel: AccessibilityHeadingLevel? = nil,
        childBehavior: AccessibilityChildBehavior? = nil,
        respondsToUserInteraction: Bool? = nil
    ) {
        self.label = label
        self.value = value
        self.hint = hint
        self.identifier = identifier
        self.traits = traits
        self.isHidden = isHidden
        self.headingLevel = headingLevel
        self.childBehavior = childBehavior
        self.respondsToUserInteraction = respondsToUserInteraction
    }

    public func body(content: Content) -> some View {
        content._accessibilityPresentation(label: label?.rawString, hidden: isHidden == true, details: details,
                                            children: childBehavior == .combine ? .combined : childBehavior == .ignore ? .replaced
                                                : childBehavior == .contain ? .contained : .separate)
    }

    /// What this modifier tells besides the label.
    var details: _AccessibilityDetails {
        var details = _AccessibilityDetails()
        details.value = value?.rawString
        details.hint = hint?.rawString
        details.identifier = identifier
        details.traits = traits
        details.removedTraits = removedTraits
        details.headingLevel = headingLevel
        details.textContentType = textContentType
        details.customContent = customContent
        details.actions = actions
        details.adjust = adjust
        details.sortPriority = sortPriority
        details.inputLabels = inputLabels
        details.activationPoint = activationPoint
        details.links = links
        details.rotors = rotors
        details.focus = focus.map { [$0] } ?? []
        details.scroll = scroll
        details.zoom = zoom.map { zoom in
            { zoom(AccessibilityZoomGestureAction(direction: $0 ? .zoomIn : .zoomOut, location: $1, point: $2)) }
        }
        #if canImport(Accessibility)
        details.chart = chart
        #endif
        return details
    }
}

/// A value that specifies how accessibility elements are exposed for children of a view.
public struct AccessibilityChildBehavior: Hashable, Sendable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let ignore = AccessibilityChildBehavior(rawValue: 0)
    public static let contain = AccessibilityChildBehavior(rawValue: 1)
    public static let combine = AccessibilityChildBehavior(rawValue: 2)
}

/// The kind of an accessible action.
public struct AccessibilityActionKind: Equatable, Sendable {
    let kind: _AccessibilityAction.Kind

    init(_ kind: _AccessibilityAction.Kind) { self.kind = kind }

    /// Something a person chooses by its name.
    public init(named name: Text) { kind = .named(name.rawString) }

    public static let `default` = AccessibilityActionKind(.press)
    public static let escape = AccessibilityActionKind(.cancel)
    /// A gesture of touch screens; a Mac offers it by its name.
    public static let magicTap = AccessibilityActionKind(.named("Activate"))
    public static let delete = AccessibilityActionKind(.delete)
    public static let showMenu = AccessibilityActionKind(.showMenu)
}

/// The category of an accessibility action. The Mac offers all the actions together.
public struct AccessibilityActionCategory: Equatable, Sendable {
    let name: String

    public init(_ name: Text) { self.name = name.rawString }
    public init(_ nameKey: LocalizedStringKey) { self.init(Text(nameKey)) }
    @_disfavoredOverload
    public init(_ nameResource: LocalizedStringResource) { self.init(Text(nameResource)) }
    @_disfavoredOverload
    public init(_ name: some StringProtocol) { self.name = String(name) }

    public static let `default` = AccessibilityActionCategory(verbatim: "default")
    public static let edit = AccessibilityActionCategory(verbatim: "edit")

    private init(verbatim name: String) { self.name = name }
}

/// How a person asks to make what a view shows bigger or smaller (`SwiftUI.AccessibilityZoomGestureAction`).
public struct AccessibilityZoomGestureAction {
    @frozen public enum Direction: Hashable, Sendable {
        case zoomIn
        case zoomOut
    }

    public let direction: Direction
    /// What it is about, as part of the frame of the view, and as a point in it.
    public let location: UnitPoint
    public let point: LayoutPoint
}

/// Assistive technologies for accessibility.
public struct AccessibilityTechnologies: SetAlgebra, Sendable {
    public var rawValue: UInt8

    public init(rawValue: UInt8 = 0) {
        self.rawValue = rawValue
    }

    public init() {
        self.rawValue = 0
    }

    public func contains(_ member: AccessibilityTechnologies) -> Bool {
        (self.rawValue & member.rawValue) == member.rawValue
    }

    public func union(_ other: AccessibilityTechnologies) -> AccessibilityTechnologies {
        AccessibilityTechnologies(rawValue: self.rawValue | other.rawValue)
    }

    public func intersection(_ other: AccessibilityTechnologies) -> AccessibilityTechnologies {
        AccessibilityTechnologies(rawValue: self.rawValue & other.rawValue)
    }

    public func symmetricDifference(_ other: AccessibilityTechnologies) -> AccessibilityTechnologies {
        AccessibilityTechnologies(rawValue: self.rawValue ^ other.rawValue)
    }

    public mutating func insert(_ newMember: AccessibilityTechnologies) -> (inserted: Bool, memberAfterInsert: AccessibilityTechnologies) {
        let inserted = !contains(newMember)
        self.rawValue |= newMember.rawValue
        return (inserted, self)
    }

    public mutating func remove(_ member: AccessibilityTechnologies) -> AccessibilityTechnologies? {
        if contains(member) {
            self.rawValue &= ~member.rawValue
            return member
        }
        return nil
    }

    public mutating func update(with newMember: AccessibilityTechnologies) -> AccessibilityTechnologies? {
        let existing = contains(newMember) ? newMember : nil
        self.rawValue |= newMember.rawValue
        return existing
    }

    public mutating func formUnion(_ other: AccessibilityTechnologies) {
        self.rawValue |= other.rawValue
    }

    public mutating func formIntersection(_ other: AccessibilityTechnologies) {
        self.rawValue &= other.rawValue
    }

    public mutating func formSymmetricDifference(_ other: AccessibilityTechnologies) {
        self.rawValue ^= other.rawValue
    }

    public static let voiceOver = AccessibilityTechnologies(rawValue: 1 << 0)
    public static let switchControl = AccessibilityTechnologies(rawValue: 1 << 1)
}

/// Options for configuring direct touch interaction in accessibility elements.
public struct AccessibilityDirectTouchOptions: OptionSet, Sendable {
    public typealias RawValue = UInt
    public let rawValue: UInt

    public init(rawValue: UInt = 0) {
        self.rawValue = rawValue
    }

    public static let silentOnTouch = AccessibilityDirectTouchOptions(rawValue: 1 << 0)
    public static let requiresActivation = AccessibilityDirectTouchOptions(rawValue: 1 << 1)
}

/// The direction of an accessibility adjustment.
public enum AccessibilityAdjustmentDirection: Sendable, Equatable, Hashable {
    case increment
    case decrement
}

/// The role of a labeled pair for accessibility.
@frozen public enum AccessibilityLabeledPairRole: Sendable, Equatable, Hashable {
    case label
    case content
}
