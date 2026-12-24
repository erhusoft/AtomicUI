import Foundation
#if canImport(Accessibility)
import Accessibility
#endif
@_spi(Host) import AtomicCore

private func attachment(_ change: (inout AccessibilityAttachmentModifier) -> Void) -> AccessibilityAttachmentModifier {
    var modifier = AccessibilityAttachmentModifier()
    change(&modifier)
    return modifier
}

extension AccessibilityAttachmentModifier {
    mutating func addCustomContent(_ key: AccessibilityCustomContentKey, _ value: Text?, isHighImportance: Bool) {
        customContent.removeAll { $0.key == key }
        guard let value else { return }
        customContent.append(_AccessibilityCustomContent(key: key, value: value.rawString,
                                                         isHighImportance: isHighImportance))
    }
}

#if canImport(Accessibility)
private func isHigh(_ importance: AXCustomContent.Importance) -> Bool { importance == .high }
#endif

nonisolated extension View {
    /// Takes `traits` away from the view, such as those a control has of itself
    /// (`SwiftUI.View.accessibilityRemoveTraits(_:)`).
    public func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(attachment { $0.removedTraits = traits })
    }

    /// Tells what kind of text the view holds, such as source code, so that it is read out suitably
    /// (`SwiftUI.View.accessibilityTextContentType(_:)`).
    public func accessibilityTextContentType(_ value: AccessibilityTextContentType)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(attachment { $0.textContentType = value })
    }

    #if canImport(Accessibility)
    /// Offers `value` under `key`, apart from the label and value (`SwiftUI.View.accessibilityCustomContent(_:_:importance:)`).
    /// A `nil` value takes away what the key had.
    public func accessibilityCustomContent(_ key: AccessibilityCustomContentKey, _ value: Text?,
                                           importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        modifier(attachment { $0.addCustomContent(key, value, isHighImportance: isHigh(importance)) })
    }

    public func accessibilityCustomContent(_ key: AccessibilityCustomContentKey, _ valueKey: LocalizedStringKey,
                                           importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityCustomContent(key, Text(valueKey), importance: importance)
    }

    public func accessibilityCustomContent<V: StringProtocol>(_ key: AccessibilityCustomContentKey, _ value: V,
                                                              importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityCustomContent(key, Text(value), importance: importance)
    }

    public func accessibilityCustomContent(_ label: Text, _ value: Text,
                                           importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityCustomContent(AccessibilityCustomContentKey(label, id: label.rawString), value, importance: importance)
    }

    public func accessibilityCustomContent(_ labelKey: LocalizedStringKey, _ value: Text,
                                           importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityCustomContent(AccessibilityCustomContentKey(labelKey), value, importance: importance)
    }

    public func accessibilityCustomContent(_ labelKey: LocalizedStringKey, _ valueKey: LocalizedStringKey,
                                           importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityCustomContent(AccessibilityCustomContentKey(labelKey), Text(valueKey), importance: importance)
    }

    public func accessibilityCustomContent<V: StringProtocol>(_ labelKey: LocalizedStringKey, _ value: V,
                                                              importance: AXCustomContent.Importance = .default)
        -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityCustomContent(AccessibilityCustomContentKey(labelKey), Text(value), importance: importance)
    }

    /// Describes the chart this view draws, so that assistive technologies can read it as data
    /// (`SwiftUI.View.accessibilityChartDescriptor(_:)`).
    public func accessibilityChartDescriptor<R: AXChartDescriptorRepresentable>(_ representable: R) -> some View {
        modifier(attachment { $0.chart = _AccessibilityChart(representable) })
    }
    #endif
}

extension ModifiedContent where Modifier == AccessibilityAttachmentModifier {
    private func changing(_ change: (inout AccessibilityAttachmentModifier) -> Void) -> Self {
        var modifier = self.modifier
        change(&modifier)
        return ModifiedContent(content: content, modifier: modifier)
    }

    public func accessibilityRemoveTraits(_ traits: AccessibilityTraits) -> Self {
        changing {
            $0.removedTraits.formUnion(traits)
            $0.traits.subtract(traits)
        }
    }

    public func accessibilityTextContentType(_ value: AccessibilityTextContentType) -> Self {
        changing { $0.textContentType = value }
    }

    #if canImport(Accessibility)
    public func accessibilityCustomContent(_ key: AccessibilityCustomContentKey, _ value: Text?,
                                           importance: AXCustomContent.Importance = .default) -> Self {
        changing { $0.addCustomContent(key, value, isHighImportance: isHigh(importance)) }
    }

    public func accessibilityCustomContent(_ key: AccessibilityCustomContentKey, _ valueKey: LocalizedStringKey,
                                           importance: AXCustomContent.Importance = .default) -> Self {
        accessibilityCustomContent(key, Text(valueKey), importance: importance)
    }

    public func accessibilityCustomContent<V: StringProtocol>(_ key: AccessibilityCustomContentKey, _ value: V,
                                                              importance: AXCustomContent.Importance = .default) -> Self {
        accessibilityCustomContent(key, Text(value), importance: importance)
    }

    public func accessibilityCustomContent(_ label: Text, _ value: Text,
                                           importance: AXCustomContent.Importance = .default) -> Self {
        accessibilityCustomContent(AccessibilityCustomContentKey(label, id: label.rawString), value, importance: importance)
    }

    public func accessibilityCustomContent(_ labelKey: LocalizedStringKey, _ value: Text,
                                           importance: AXCustomContent.Importance = .default) -> Self {
        accessibilityCustomContent(AccessibilityCustomContentKey(labelKey), value, importance: importance)
    }

    public func accessibilityCustomContent(_ labelKey: LocalizedStringKey, _ valueKey: LocalizedStringKey,
                                           importance: AXCustomContent.Importance = .default) -> Self {
        accessibilityCustomContent(AccessibilityCustomContentKey(labelKey), Text(valueKey), importance: importance)
    }

    public func accessibilityCustomContent<V: StringProtocol>(_ labelKey: LocalizedStringKey, _ value: V,
                                                              importance: AXCustomContent.Importance = .default) -> Self {
        accessibilityCustomContent(AccessibilityCustomContentKey(labelKey), Text(value), importance: importance)
    }
    #endif
}
