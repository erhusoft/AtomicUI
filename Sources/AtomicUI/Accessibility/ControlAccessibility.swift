import Foundation
@_spi(Host) import AtomicCore

/// Says that the label of a control names it, or gives the control the label that is hidden.
struct _AccessibilityPair<Label: View, Control: View, Content: View>: _RemoveGlobalActorIsolation, View {
    @Namespace private var pair
    let label: Label
    let control: Control
    let isLabelHidden: Bool
    /// Arranges the label and the control.
    @ViewBuilder let content: (_ label: AnyView, _ control: AnyView) -> Content

    var body: some View {
        if isLabelHidden {
            content(AnyView(EmptyView()), AnyView(control._accessibilityLabel(from: label.environment(\.labelsHidden, false))))
        } else {
            content(AnyView(label._accessibility { $0.links = [.label(_NamespacedID(0, in: pair))] }),
                    AnyView(control._accessibility { $0.links = [.content(_NamespacedID(0, in: pair))] }))
        }
    }
}

nonisolated extension View {
    /// Says that the view is a control that a person turns on and off.
    nonisolated func _accessibilityToggle(_ role: _AccessibilityRole, isOn: Bool, isMixed: Bool = false) -> some View {
        _accessibility(role) { $0.number = isMixed ? 2 : isOn ? 1 : 0 }
    }

    /// A row of a list or a table, with its elements in it.
    nonisolated func _accessibilityRow(isSelected: Bool = false, level: Int? = nil, select: (() -> Void)? = nil) -> some View {
        _accessibility(.row, children: .contained) {
            if isSelected { $0.traits = .isSelected }
            if let select { $0.actions = [_AccessibilityAction(.press, handler: select)] }
        }
    }

    /// The frame that a view with its own elements has around them.
    nonisolated func _accessibilityContainer(_ role: _AccessibilityRole) -> some View {
        _accessibility(role, children: .contained)
    }
}
