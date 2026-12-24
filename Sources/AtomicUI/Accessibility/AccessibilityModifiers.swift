import Foundation
import AtomicCore

nonisolated extension View {
    /// Sets an explicit accessibility label for the view.
    public func accessibilityLabel(_ label: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(label: label))
    }

    /// Sets an explicit accessibility label using a localized string key.
    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityLabel(Text(labelKey))
    }

    /// Sets an explicit accessibility label using a string.
    public func accessibilityLabel<S: StringProtocol>(_ string: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityLabel(Text(string))
    }

    /// Sets the accessibility value for the view.
    public func accessibilityValue(_ value: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(value: value))
    }

    /// Sets the accessibility value using a localized string key.
    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityValue(Text(valueKey))
    }

    /// Sets the accessibility value using a string.
    public func accessibilityValue<S: StringProtocol>(_ string: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityValue(Text(string))
    }

    /// Sets an accessibility hint for the view.
    public func accessibilityHint(_ hint: Text) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(hint: hint))
    }

    /// Sets an accessibility hint using a localized string key.
    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityHint(Text(hintKey))
    }

    /// Sets an accessibility hint using a string.
    public func accessibilityHint<S: StringProtocol>(_ string: S) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityHint(Text(string))
    }

    /// Sets an accessibility identifier for the view.
    public func accessibilityIdentifier(_ identifier: String) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(identifier: identifier))
    }

    /// Adds the specified traits to the view's accessibility element.
    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(traits: traits))
    }

    /// Specifies whether the view is hidden from accessibility technologies.
    public func accessibilityHidden(_ isHidden: Bool) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(isHidden: isHidden))
    }

    /// Sets the heading level for the accessible element.
    public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(headingLevel: level))
    }

    /// Configures the accessibility element behavior for children.
    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(childBehavior: children))
    }

    /// Sets whether the view responds to user interaction in accessibility mode.
    public func accessibilityRespondsToUserInteraction(_ respondsToUserInteraction: Bool = true) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(AccessibilityAttachmentModifier(respondsToUserInteraction: respondsToUserInteraction))
    }
}

// Chainable modifiers on ModifiedContent with AccessibilityAttachmentModifier
extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    public func accessibilityLabel(_ label: Text) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.label = label
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityLabel(_ labelKey: LocalizedStringKey) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        accessibilityLabel(Text(labelKey))
    }

    public func accessibilityLabel<S: StringProtocol>(_ string: S) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        accessibilityLabel(Text(string))
    }

    public func accessibilityValue(_ value: Text) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.value = value
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityValue(_ valueKey: LocalizedStringKey) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        accessibilityValue(Text(valueKey))
    }

    public func accessibilityValue<S: StringProtocol>(_ string: S) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        accessibilityValue(Text(string))
    }

    public func accessibilityHint(_ hint: Text) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.hint = hint
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityHint(_ hintKey: LocalizedStringKey) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        accessibilityHint(Text(hintKey))
    }

    public func accessibilityHint<S: StringProtocol>(_ string: S) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        accessibilityHint(Text(string))
    }

    public func accessibilityIdentifier(_ identifier: String) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.identifier = identifier
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityAddTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.traits.formUnion(traits)
        mod.removedTraits.subtract(traits)
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityHidden(_ isHidden: Bool) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.isHidden = isHidden
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityHeading(_ level: AccessibilityHeadingLevel) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.headingLevel = level
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityElement(children: AccessibilityChildBehavior = .ignore) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.childBehavior = children
        return ModifiedContent(content: self.content, modifier: mod)
    }

    public func accessibilityRespondsToUserInteraction(_ responds: Bool = true) -> ModifiedContent<Content, AccessibilityAttachmentModifier> {
        var mod = self.modifier
        mod.respondsToUserInteraction = responds
        return ModifiedContent(content: self.content, modifier: mod)
    }
}
