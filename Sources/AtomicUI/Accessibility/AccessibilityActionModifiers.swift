import Foundation
@_spi(Host) import AtomicCore
import struct AtomicGraphics.CGPoint

private func attachment(_ change: (inout AccessibilityAttachmentModifier) -> Void) -> AccessibilityAttachmentModifier {
    var modifier = AccessibilityAttachmentModifier()
    change(&modifier)
    return modifier
}

public typealias _AccessibleView<Base: View> = ModifiedContent<Base, AccessibilityAttachmentModifier>

// MARK: - Attributes that can be turned off

nonisolated extension View {
    /// The same as the one without `isEnabled`, or nothing when it is false.
    nonisolated private func when(_ isEnabled: Bool, _ change: (inout AccessibilityAttachmentModifier) -> Void) -> _AccessibleView<Self> {
        modifier(attachment { if isEnabled { change(&$0) } })
    }

    nonisolated public func accessibilityLabel(_ label: Text, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.label = label }
    }
    nonisolated public func accessibilityLabel(_ labelKey: LocalizedStringKey, isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityLabel(Text(labelKey), isEnabled: isEnabled)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityLabel<S: StringProtocol>(_ label: S, isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityLabel(Text(label), isEnabled: isEnabled)
    }

    nonisolated public func accessibilityValue(_ valueDescription: Text, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.value = valueDescription }
    }
    nonisolated public func accessibilityValue(_ valueKey: LocalizedStringKey, isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityValue(Text(valueKey), isEnabled: isEnabled)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityValue<S: StringProtocol>(_ value: S, isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityValue(Text(value), isEnabled: isEnabled)
    }

    nonisolated public func accessibilityHint(_ hint: Text, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.hint = hint }
    }
    nonisolated public func accessibilityHint(_ hintKey: LocalizedStringKey, isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityHint(Text(hintKey), isEnabled: isEnabled)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityHint<S: StringProtocol>(_ hint: S, isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityHint(Text(hint), isEnabled: isEnabled)
    }

    nonisolated public func accessibilityIdentifier(_ identifier: String, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.identifier = identifier }
    }
    nonisolated public func accessibilityHidden(_ hidden: Bool, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.isHidden = hidden }
    }
    nonisolated public func accessibilityRespondsToUserInteraction(_ responds: Bool, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.respondsToUserInteraction = responds }
    }

    /// Other names a person may say to reach the view (`SwiftUI.View.accessibilityInputLabels(_:)`).
    nonisolated public func accessibilityInputLabels(_ inputLabels: [Text]) -> _AccessibleView<Self> {
        accessibilityInputLabels(inputLabels, isEnabled: true)
    }
    nonisolated public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey]) -> _AccessibleView<Self> {
        accessibilityInputLabels(inputLabelKeys.map { Text($0) }, isEnabled: true)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityInputLabels<S: StringProtocol>(_ inputLabels: [S]) -> _AccessibleView<Self> {
        accessibilityInputLabels(inputLabels.map { Text($0) }, isEnabled: true)
    }
    nonisolated public func accessibilityInputLabels(_ inputLabels: [Text], isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.inputLabels = inputLabels.map(\.plainString) }
    }
    nonisolated public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey], isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityInputLabels(inputLabelKeys.map { Text($0) }, isEnabled: isEnabled)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityInputLabels<S: StringProtocol>(_ inputLabels: [S], isEnabled: Bool) -> _AccessibleView<Self> {
        accessibilityInputLabels(inputLabels.map { Text($0) }, isEnabled: isEnabled)
    }

    /// Reads the view before others with a lower number (`SwiftUI.View.accessibilitySortPriority(_:)`).
    nonisolated public func accessibilitySortPriority(_ sortPriority: Double) -> _AccessibleView<Self> {
        when(true) { $0.sortPriority = sortPriority }
    }

    /// Where the view is clicked for the person (`SwiftUI.View.accessibilityActivationPoint(_:)`).
    nonisolated public func accessibilityActivationPoint(_ activationPoint: UnitPoint) -> _AccessibleView<Self> {
        accessibilityActivationPoint(activationPoint, isEnabled: true)
    }
    nonisolated public func accessibilityActivationPoint(_ activationPoint: UnitPoint, isEnabled: Bool) -> _AccessibleView<Self> {
        when(isEnabled) { $0.activationPoint = .unit(activationPoint) }
    }
    nonisolated public func accessibilityActivationPoint(_ activationPoint: AtomicGraphics.CGPoint.PlatformValue) -> _AccessibleView<Self> {
        accessibilityActivationPoint(activationPoint, isEnabled: true)
    }
    nonisolated public func accessibilityActivationPoint(
        _ activationPoint: AtomicGraphics.CGPoint.PlatformValue, isEnabled: Bool
    ) -> _AccessibleView<Self> {
        let point = AtomicGraphics.CGPoint(platformValue: activationPoint)
        return when(isEnabled) { $0.activationPoint = .absolute(x: Double(point.x), y: Double(point.y)) }
    }
}

// MARK: - Actions

nonisolated extension View {
    /// Something assistive technologies can ask the view to do (`SwiftUI.View.accessibilityAction(_:_:)`).
    nonisolated public func accessibilityAction(
        _ actionKind: AccessibilityActionKind = .default, _ handler: @escaping () -> Void
    ) -> _AccessibleView<Self> {
        when(true) { $0.actions.append(_AccessibilityAction(actionKind.kind, handler: handler)) }
    }

    /// Something to ask of the view, named by the texts of `label` (`SwiftUI.View.accessibilityAction(action:label:)`).
    nonisolated public func accessibilityAction<Label: View>(
        action: @escaping () -> Void, @ViewBuilder label: () -> Label
    ) -> some View {
        _accessibilityAction(named: label(), action)
    }

    /// Offers what each button of `content` does (`SwiftUI.View.accessibilityActions(_:)`).
    nonisolated public func accessibilityActions<Content: View>(@ViewBuilder _ content: () -> Content) -> some View {
        _accessibilityActions(from: content())
    }
    nonisolated public func accessibilityActions<Content: View>(
        category: AccessibilityActionCategory, @ViewBuilder _ content: () -> Content
    ) -> some View {
        _accessibilityActions(from: content())
    }

    /// Scrolls the view toward an edge when a person asks to (`SwiftUI.View.accessibilityScrollAction(_:)`).
    nonisolated public func accessibilityScrollAction(_ handler: @escaping (Edge) -> Void) -> _AccessibleView<Self> {
        when(true) { $0.scroll = handler }
    }

    /// Makes what the view shows bigger or smaller (`SwiftUI.View.accessibilityZoomAction(_:)`). The Mac has no gesture for it.
    nonisolated public func accessibilityZoomAction(
        _ handler: @escaping (AccessibilityZoomGestureAction) -> Void
    ) -> _AccessibleView<Self> {
        when(true) { $0.zoom = handler }
    }
    nonisolated public func accessibilityAction(named name: Text, _ handler: @escaping () -> Void) -> _AccessibleView<Self> {
        accessibilityAction(AccessibilityActionKind(named: name), handler)
    }
    nonisolated public func accessibilityAction(named nameKey: LocalizedStringKey, _ handler: @escaping () -> Void) -> _AccessibleView<Self> {
        accessibilityAction(named: Text(nameKey), handler)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityAction<S: StringProtocol>(named name: S, _ handler: @escaping () -> Void) -> _AccessibleView<Self> {
        accessibilityAction(named: Text(name), handler)
    }

    /// Changes the value of the view one step (`SwiftUI.View.accessibilityAdjustableAction(_:)`).
    nonisolated public func accessibilityAdjustableAction(
        _ handler: @escaping (AccessibilityAdjustmentDirection) -> Void
    ) -> _AccessibleView<Self> {
        when(true) { $0.adjust = { handler($0 ? .increment : .decrement) } }
    }

    // MARK: Other elements in place of the view

    /// Presents another view to assistive technologies instead of this one
    /// (`SwiftUI.View.accessibilityRepresentation(representation:)`).
    public func accessibilityRepresentation<V: View>(@ViewBuilder representation: () -> V) -> some View {
        _accessibilityRepresentation(representation())
    }

    /// Gives a view elements it does not draw (`SwiftUI.View.accessibilityChildren(children:)`).
    public func accessibilityChildren<V: View>(@ViewBuilder children: () -> V) -> some View {
        _accessibilityChildren(children())
    }

    /// These say something to other systems only: the large text of a bar and a surface that takes every touch belong to
    /// touch screens, and the colors of a Mac are inverted on the whole screen.
    nonisolated public func accessibilityIgnoresInvertColors(_ active: Bool = true) -> some View { self }
    nonisolated public func accessibilityShowsLargeContentViewer() -> some View { self }
    nonisolated public func accessibilityShowsLargeContentViewer<V: View>(@ViewBuilder _ largeContentView: () -> V) -> some View { self }
    nonisolated public func accessibilityDirectTouch(
        _ isDirectTouchArea: Bool = true, options: AccessibilityDirectTouchOptions = []
    ) -> _AccessibleView<Self> { when(true) { _ in } }
}

// MARK: - Labels, pairs and places

nonisolated extension View {
    /// Names the view with the texts of `content`, which is handed the label it has
    /// (`SwiftUI.View.accessibilityLabel(content:)`).
    nonisolated public func accessibilityLabel<V: View>(
        @ViewBuilder content: (_ label: PlaceholderContentView<Self>) -> V
    ) -> some View {
        _accessibilityLabel(from: content(PlaceholderContentView(Text(verbatim: _ownAccessibilityLabel), as: Self.self)))
    }

    /// Says that a view is the label of another one, apart from it (`SwiftUI.View.accessibilityLabeledPair(role:id:in:)`).
    nonisolated public func accessibilityLabeledPair<ID: Hashable>(
        role: AccessibilityLabeledPairRole, id: ID, in namespace: Namespace.ID
    ) -> some View {
        when(true) {
            let id = _NamespacedID(id, in: namespace)
            $0.links = [role == .label ? .label(id) : .content(id)]
        }
    }

    /// Lets a person go from the view to the others with the same identifier
    /// (`SwiftUI.View.accessibilityLinkedGroup(id:in:)`).
    nonisolated public func accessibilityLinkedGroup<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View {
        when(true) { $0.links = [.group(_NamespacedID(id, in: namespace))] }
    }

    /// Where a drag can start or end in the view, for technologies that move the pointer. The Mac has none that asks.
    nonisolated public func accessibilityDragPoint(
        _ point: UnitPoint, description: Text, isEnabled: Bool = true
    ) -> _AccessibleView<Self> { when(true) { _ in } }
    nonisolated public func accessibilityDragPoint(
        _ point: UnitPoint, description: LocalizedStringKey, isEnabled: Bool = true
    ) -> _AccessibleView<Self> { when(true) { _ in } }
    @_disfavoredOverload
    nonisolated public func accessibilityDragPoint<S: StringProtocol>(
        _ point: UnitPoint, description: S, isEnabled: Bool = true
    ) -> _AccessibleView<Self> { when(true) { _ in } }
    nonisolated public func accessibilityDropPoint(
        _ point: UnitPoint, description: Text, isEnabled: Bool = true
    ) -> _AccessibleView<Self> { when(true) { _ in } }
    nonisolated public func accessibilityDropPoint(
        _ point: UnitPoint, description: LocalizedStringKey, isEnabled: Bool = true
    ) -> _AccessibleView<Self> { when(true) { _ in } }
    @_disfavoredOverload
    nonisolated public func accessibilityDropPoint<S: StringProtocol>(
        _ point: UnitPoint, description: S, isEnabled: Bool = true
    ) -> _AccessibleView<Self> { when(true) { _ in } }
}
