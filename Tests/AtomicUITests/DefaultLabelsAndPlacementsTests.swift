import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Default Labels and Placements Tests")
@MainActor
struct DefaultLabelsAndPlacementsTests {

    @Test("Default Label structs and views")
    func defaultLabelsBasics() {
        let buttonLabel = DefaultButtonLabel()
        _ = type(of: buttonLabel.body)

        let dateProgressLabel = DefaultDateProgressLabel()
        _ = type(of: dateProgressLabel.body)

        let settingsLabel = DefaultSettingsLinkLabel()
        _ = type(of: settingsLabel.body)

        let shareLabel = DefaultShareLinkLabel()
        _ = type(of: shareLabel.body)

        let tabLabel = DefaultTabLabel()
        _ = type(of: tabLabel.body)

        let windowToggleLabel = DefaultWindowVisibilityToggleLabel(title: "Show Notes")
        _ = type(of: windowToggleLabel.body)
    }

    @Test("Placements and severity structs")
    func placementsAndSeverityBasics() {
        let containerPlacement = ContainerBackgroundPlacement()
        #expect(type(of: containerPlacement) == ContainerBackgroundPlacement.self)

        let marginPlacement = ContentMarginPlacement()
        #expect(type(of: marginPlacement) == ContentMarginPlacement.self)

        let toolbarPlacement = ContentToolbarPlacement()
        #expect(type(of: toolbarPlacement) == ContentToolbarPlacement.self)

        let searchPlacement = SearchFieldPlacement()
        #expect(type(of: searchPlacement) == SearchFieldPlacement.self)

        let suggestionsPlacement: SearchSuggestionsPlacement.Set = [.menu]
        #expect(suggestionsPlacement.contains(.menu) && !suggestionsPlacement.contains(.content))

        let formattingPlacement = TextInputFormattingControlPlacement()
        #expect(type(of: formattingPlacement) == TextInputFormattingControlPlacement.self)

        let dialogSeverity = DialogSeverity()
        #expect(type(of: dialogSeverity) == DialogSeverity.self)
    }

    @Test("DefaultToolbarItem and ToolbarDefaultItemKind")
    func toolbarDefaultItemsBasics() {
        let kind = ToolbarDefaultItemKind()
        #expect(type(of: kind) == ToolbarDefaultItemKind.self)

        let defaultItem = DefaultToolbarItem(kind: .search)
        #expect(defaultItem._entries()?.isEmpty == true)
    }

    @Test("Default focus and Digital Crown")
    func defaultFocusAndCrownBasics() {
        let priority = DefaultFocusEvaluationPriority()
        #expect(type(of: priority) == DefaultFocusEvaluationPriority.self)

        let crownEvent = DigitalCrownEvent()
        #expect(type(of: crownEvent) == DigitalCrownEvent.self)

        let crownModifier = _DigitalCrownModifier()
        #expect(type(of: crownModifier) == _DigitalCrownModifier.self)

        let focusModifier = _DefaultFocusModifier()
        #expect(type(of: focusModifier) == _DefaultFocusModifier.self)
    }
}
