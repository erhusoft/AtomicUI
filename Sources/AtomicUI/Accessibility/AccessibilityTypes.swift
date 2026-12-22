import Foundation
@_spi(Host) import AtomicCore

/// A view modifier that associates accessibility information with a view.
public struct AccessibilityAttachmentModifier: ViewModifier {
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
                                            children: childBehavior == .combine ? .combined : childBehavior == .ignore ? .replaced : .separate)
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
    public let name: String

    public init(named name: Text) {
        if case .verbatim(let str) = name.storage {
            self.name = str
        } else {
            self.name = ""
        }
    }

    public init(name: String) {
        self.name = name
    }

    public static let `default` = AccessibilityActionKind(name: "default")
    public static let escape = AccessibilityActionKind(name: "escape")
    public static let magicTap = AccessibilityActionKind(name: "magicTap")
    public static let delete = AccessibilityActionKind(name: "delete")
    public static let showMenu = AccessibilityActionKind(name: "showMenu")
}

/// The category of an accessibility action.
public struct AccessibilityActionCategory: Equatable, Sendable {
    public let name: String

    public init(_ name: Text) {
        if case .verbatim(let str) = name.storage {
            self.name = str
        } else {
            self.name = ""
        }
    }

    public init(_ nameKey: LocalizedStringKey) {
        self.name = nameKey.plainString
    }

    public init(_ name: some StringProtocol) {
        self.name = String(name)
    }

    public static let `default` = AccessibilityActionCategory("default")
    public static let edit = AccessibilityActionCategory("edit")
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

/// An entry in an accessibility rotor.
public struct AccessibilityRotorEntry<ID: Hashable>: Identifiable {
    public var id: ID
    public var label: Text

    public init(_ label: Text, id: ID) {
        self.label = label
        self.id = id
    }

    public init(_ labelKey: LocalizedStringKey, id: ID) {
        self.label = Text(labelKey)
        self.id = id
    }
}
extension AccessibilityRotorEntry: Sendable where ID: Sendable {}
