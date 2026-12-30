#if canImport(AppKit)
import Testing
import Combine
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Feedback, Gestures, Tabs, Tables, and Share Types Tests")
@MainActor
struct FeedbackTabsTablesAndShareTests {

    @Test("SelectionShapeStyle and SensoryFeedback")
    func testShapeStyleAndFeedback() {
        let style = SelectionShapeStyle()
        #expect(type(of: style) == SelectionShapeStyle.self)

        let successFeedback = SensoryFeedback.success
        #expect(successFeedback == .success)
        #expect(SensoryFeedback.warning == .warning)
        #expect(SensoryFeedback.error == .error)
        #expect(SensoryFeedback.selection == .selection)
        #expect(SensoryFeedback.impact == .impact)
    }

    @Test("SequenceGesture and SpatialGestures")
    @MainActor
    func testGestureTypes() {
        struct DummyGesture: Gesture {
            typealias Value = Void
            var body: Never { fatalError() }
        }

        let first = DummyGesture()
        let second = DummyGesture()
        let seq = SequenceGesture(first, second)
        #expect(type(of: seq) == SequenceGesture<DummyGesture, DummyGesture>.self)

        let spatialEventGesture = SpatialEventGesture()
        #expect(type(of: spatialEventGesture) == SpatialEventGesture.self)

        let spatialTap = SpatialTapGesture(count: 2)
        #expect(spatialTap.count == 2)

        let events = SpatialEventCollection()
        #expect(events.isEmpty)
    }

    @Test("Settings and SettingsLink")
    @MainActor
    func testSettingsAndLink() {
        let settingsScene = Settings {
            Text("General Settings")
        }
        let _ = settingsScene.body

        let link = SettingsLink {
            Text("Open Settings")
        }
        let _ = link.body
    }

    @Test("ShareLink and SharePreview")
    @MainActor
    func testShareLinkAndPreview() {
        let url = URL(string: "https://apple.com")!
        let preview = SharePreview("Apple", image: Image("logo"))
        #expect(preview.title.displayString == "Apple")

        let link = ShareLink(item: url, preview: preview)
        #expect(link.content.items.count == 1 && link.content.items[0].title == "Apple")

        let defaultLink = ShareLink("Share", item: url, message: Text("Look"))
        #expect(defaultLink.content.items[0].item as? URL == url && defaultLink.content.message == "Look")
    }

    @Test("SnapshotData and SnapshotResponse")
    func testSnapshotTypes() {
        let data = SnapshotData()
        #expect(type(of: data) == SnapshotData.self)

        let response = SnapshotResponse(isSuccess: true)
        #expect(response.isSuccess == true)
    }

    @Test("SpacerSizing, SpringLoadingBehavior, SubmitLabel, SubmitTriggers")
    func testSizingAndSubmitTypes() {
        let sizing = SpacerSizing.flexible
        #expect(sizing == .flexible)

        let springLoading = SpringLoadingBehavior.automatic
        #expect(springLoading == .automatic)
        #expect(SpringLoadingBehavior.disabled == .disabled)

        let label = SubmitLabel.done
        #expect(label == .done)
        #expect(SubmitLabel.go == .go)
        #expect(SubmitLabel.search == .search)

        var triggers: SubmitTriggers = []
        triggers.insert(.text)
        #expect(triggers.contains(.text))
    }

    @Test("SubscriptionView, SurroundingsEffect, SymbolEffectTransition")
    @MainActor
    func testViewsAndEffects() {
        let subView = SubscriptionView(content: Text("Stream"), publisher: Just(1)) { _ in }
        let _ = subView.body

        let surroundings = SurroundingsEffect.systemDefault
        #expect(surroundings == .systemDefault)

        let symbolTransition = SymbolEffectTransition()
        #expect(type(of: symbolTransition) == SymbolEffectTransition.self)
    }

    @Test("TabContentBuilder, TabCustomizationBehavior, TabViewCustomization")
    func testTabCustomization() {
        let tab1 = Tab("Home", systemImage: "house") { Text("Home") }
        let tab2 = Tab("Settings", systemImage: "gear") { Text("Settings") }

        let group = TabContentBuilder<Never>.buildBlock(tab1, tab2)
        #expect(group._tabs().count == 2)

        let behavior = TabCustomizationBehavior.automatic
        #expect(behavior == .automatic)

        var customization = TabViewCustomization()
        customization[sidebarVisibility: "home"] = .hidden
        #expect(customization[tab: "home"].sidebarVisibility == .hidden)
        customization.resetVisibility()
        #expect(customization[sidebarVisibility: "home"] == .automatic)
    }

    @Test("TableColumnCustomization, TableColumnCustomizationBehavior, TableColumnForEach")
    @MainActor
    func testTableColumns() {
        #expect(TableColumnCustomizationBehavior.all.contains(.resize))

        struct Item: Identifiable {
            let id: Int
            let title: String
        }

        let items = [Item(id: 1, title: "Col1"), Item(id: 2, title: "Col2")]
        let forEachCol = TableColumnForEach(items) { item in
            TableColumn(item.title) { (row: Item) in
                Text(row.title)
            }
        }
        #expect(forEachCol._tableColumns().count == 2)

        var choices = TableColumnCustomization<Item>()
        choices[visibility: "title"] = .hidden
        #expect(choices[visibility: "title"] == .hidden)
        #expect(choices[visibility: "other"] == .automatic)
    }
}
#endif
