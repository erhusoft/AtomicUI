import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Default Labels and Placements Tests")
struct DefaultLabelsAndPlacementsTests {

    @Test("Default Label structs and views")
    func defaultLabelsBasics() {
        let buttonLabel = DefaultButtonLabel()
        #expect(type(of: buttonLabel.body) != nil)

        let dateProgressLabel = DefaultDateProgressLabel()
        #expect(type(of: dateProgressLabel.body) != nil)

        let settingsLabel = DefaultSettingsLinkLabel()
        #expect(type(of: settingsLabel.body) != nil)

        let shareLabel = DefaultShareLinkLabel()
        #expect(type(of: shareLabel.body) != nil)

        let tabLabel = DefaultTabLabel()
        #expect(type(of: tabLabel.body) != nil)

        let windowToggleLabel = DefaultWindowVisibilityToggleLabel()
        #expect(type(of: windowToggleLabel.body) != nil)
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

        let suggestionsPlacement = SearchSuggestionsPlacement()
        #expect(type(of: suggestionsPlacement) == SearchSuggestionsPlacement.self)

        let formattingPlacement = TextInputFormattingControlPlacement()
        #expect(type(of: formattingPlacement) == TextInputFormattingControlPlacement.self)

        let dialogSeverity = DialogSeverity()
        #expect(type(of: dialogSeverity) == DialogSeverity.self)
    }

    @Test("DefaultToolbarItem and ToolbarDefaultItemKind")
    func toolbarDefaultItemsBasics() {
        let kind = ToolbarDefaultItemKind()
        #expect(type(of: kind) == ToolbarDefaultItemKind.self)

        let defaultItem = DefaultToolbarItem()
        #expect(type(of: defaultItem) == DefaultToolbarItem.self)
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
