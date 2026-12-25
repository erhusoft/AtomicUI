import AtomicCore

private struct LabelsHiddenKey: EnvironmentKey {
    static let defaultValue = false
}

private struct LabelsVisibilityKey: EnvironmentKey {
    static let defaultValue = Visibility.automatic
}

extension EnvironmentValues {
    /// Whether the controls within hide their labels. Nothing inside of `labelsHidden()` shows them again, while of
    /// several `labelsVisibility(_:)` the innermost one counts.
    public var labelsHidden: Bool {
        get { self[LabelsHiddenKey.self] || labelsVisibility == .hidden }
        set {
            self[LabelsHiddenKey.self] = newValue
            labelsVisibility = newValue ? .hidden : .automatic
        }
    }

    /// Whether the labels of the controls are shown (`SwiftUI.EnvironmentValues.labelsVisibility`).
    public var labelsVisibility: Visibility {
        get { self[LabelsVisibilityKey.self] }
        set { self[LabelsVisibilityKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Hides the labels of the controls within, such as toggles, pickers, sliders and date pickers, and keeps the
    /// controls (`SwiftUI.View.labelsHidden()`).
    public func labelsHidden() -> some View {
        environment(\.labelsHidden, true)
    }
}

/// The label of a control: nothing while labels are hidden.
public struct _HideableLabel<Label: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.labelsHidden) private var labelsHidden
    let label: Label

    public init(_ label: Label) { self.label = label }

    public var body: some View {
        if !labelsHidden { label }
    }
}
