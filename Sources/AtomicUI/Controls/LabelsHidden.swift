import AtomicCore

private struct LabelsHiddenKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether the controls within hide their labels (`.labelsHidden()`).
    public var labelsHidden: Bool {
        get { self[LabelsHiddenKey.self] }
        set { self[LabelsHiddenKey.self] = newValue }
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
