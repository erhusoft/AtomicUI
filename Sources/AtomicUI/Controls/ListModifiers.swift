import AtomicCore

/// What a modifier of a row asks of the list that holds it. Outside a list it changes nothing.
public struct _ListRowTraitModifier: _RemoveGlobalActorIsolation, ViewModifier {
    enum Trait {
        case separator(Visibility, VerticalEdge.Set)
        case separatorTint(Color?, VerticalEdge.Set)
        case itemTint(Color?)
        case deleteDisabled(Bool)
        case moveDisabled(Bool)
        case selectionDisabled(Bool)
    }

    let trait: Trait

    public func body(content: Content) -> some View { content }
}

/// What the modifiers around a list ask of all its rows.
struct ListSettings {
    var separators: Visibility = .automatic
    var separatorTint: Color?
    var itemTint: Color?
    var alternatesBackgrounds: Bool?
    var isSelectionDisabled = false
    var hidesColumnHeaders = false
    var menu: ((Set<AnyHashable>) -> AnyView)?
    var primaryAction: ((Set<AnyHashable>) -> Void)?
}

private struct ListSettingsKey: EnvironmentKey {
    static var defaultValue: ListSettings { ListSettings() }
}

extension EnvironmentValues {
    var _listSettings: ListSettings {
        get { self[ListSettingsKey.self] }
        set { self[ListSettingsKey.self] = newValue }
    }
}

nonisolated extension View {
    nonisolated private func rowTrait(_ trait: _ListRowTraitModifier.Trait) -> ModifiedContent<Self, _ListRowTraitModifier> {
        modifier(_ListRowTraitModifier(trait: trait))
    }

    /// Shows or hides the lines at the edges of this row of a list (`SwiftUI.View.listRowSeparator(_:edges:)`).
    nonisolated public func listRowSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View {
        rowTrait(.separator(visibility, edges))
    }

    /// Colors the lines at the edges of this row of a list (`SwiftUI.View.listRowSeparatorTint(_:edges:)`).
    nonisolated public func listRowSeparatorTint(_ color: Color?, edges: VerticalEdge.Set = .all) -> some View {
        rowTrait(.separatorTint(color, edges))
    }

    /// Shows or hides the lines of the sections of a list (`SwiftUI.View.listSectionSeparator(_:edges:)`).
    nonisolated public func listSectionSeparator(_ visibility: Visibility, edges: VerticalEdge.Set = .all) -> some View {
        rowTrait(.separator(visibility, edges))
    }

    /// Colors the lines of the sections of a list (`SwiftUI.View.listSectionSeparatorTint(_:edges:)`).
    nonisolated public func listSectionSeparatorTint(_ color: Color?, edges: VerticalEdge.Set = .all) -> some View {
        rowTrait(.separatorTint(color, edges))
    }

    /// Colors the icons of the rows within (`SwiftUI.View.listItemTint(_:)`).
    nonisolated public func listItemTint(_ tint: Color?) -> some View {
        rowTrait(.itemTint(tint)).transformEnvironment(\._listSettings) { $0.itemTint = tint }
    }

    /// (`SwiftUI.View.listItemTint(_:)`)
    nonisolated public func listItemTint(_ tint: ListItemTint?) -> some View { listItemTint(tint?.color) }

    /// Keeps this row of a list from being deleted (`SwiftUI.View.deleteDisabled(_:)`).
    nonisolated public func deleteDisabled(_ isDisabled: Bool) -> some View { rowTrait(.deleteDisabled(isDisabled)) }

    /// Keeps this row of a list where it is (`SwiftUI.View.moveDisabled(_:)`).
    nonisolated public func moveDisabled(_ isDisabled: Bool) -> some View { rowTrait(.moveDisabled(isDisabled)) }

    /// Keeps this row of a list, or the ones within, from being chosen (`SwiftUI.View.selectionDisabled(_:)`).
    nonisolated public func selectionDisabled(_ isDisabled: Bool = true) -> some View {
        rowTrait(.selectionDisabled(isDisabled)).transformEnvironment(\._listSettings) {
            if isDisabled { $0.isSelectionDisabled = true }
        }
    }

    /// Darkens every other row of the lists and tables within (`SwiftUI.View.alternatingRowBackgrounds(_:)`).
    nonisolated public func alternatingRowBackgrounds(_ behavior: AlternatingRowBackgroundBehavior = .enabled) -> some View {
        transformEnvironment(\._listSettings) {
            $0.alternatesBackgrounds = behavior == .automatic ? nil : behavior == .enabled
        }
    }

    /// Shows or hides the headers of the tables within (`SwiftUI.View.tableColumnHeaders(_:)`).
    nonisolated public func tableColumnHeaders(_ visibility: Visibility) -> some View {
        transformEnvironment(\._listSettings) { $0.hidesColumnHeaders = visibility == .hidden }
    }

    /// Opens a menu about the rows chosen in the lists and tables within, and runs `primaryAction` when they are clicked
    /// twice (`SwiftUI.View.contextMenu(forSelectionType:menu:primaryAction:)`).
    nonisolated public func contextMenu<I: Hashable, M: View>(
        forSelectionType itemType: I.Type = I.self, @ViewBuilder menu: @escaping (Set<I>) -> M,
        primaryAction: ((Set<I>) -> Void)? = nil
    ) -> some View {
        func items(_ values: Set<AnyHashable>) -> Set<I> { Set(values.compactMap { $0.base as? I }) }
        return transformEnvironment(\._listSettings) {
            $0.menu = { AnyView(menu(items($0))) }
            $0.primaryAction = primaryAction.map { action in { action(items($0)) } }
        }
    }

    /// Lays the choices of the radio groups within side by side (`SwiftUI.View.horizontalRadioGroupLayout()`).
    nonisolated public func horizontalRadioGroupLayout() -> some View { environment(\._isRadioGroupHorizontal, true) }

    /// Shows or hides the labels of the controls within (`SwiftUI.View.labelsVisibility(_:)`).
    nonisolated public func labelsVisibility(_ visibility: Visibility) -> some View {
        environment(\.labelsHidden, visibility == .hidden)
    }
}

private struct RadioGroupKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    var _isRadioGroupHorizontal: Bool {
        get { self[RadioGroupKey.self] }
        set { self[RadioGroupKey.self] = newValue }
    }

    /// Whether the labels of the controls are shown (`SwiftUI.EnvironmentValues.labelsVisibility`).
    public var labelsVisibility: Visibility {
        get { labelsHidden ? .hidden : .automatic }
        set { labelsHidden = newValue == .hidden }
    }
}
