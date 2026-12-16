import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Feedback, Gestures, Tabs, Tables, and Share Types Tests")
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
        #expect(preview.title == "Apple")

        let link = ShareLink(item: url, preview: preview)
        let _ = link.body

        let defaultLink = ShareLink("Share", item: url)
        let _ = defaultLink.body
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
        let subView = SubscriptionView(content: Text("Stream"))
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

        let group = TabContentBuilder.buildBlock(tab1, tab2)
        #expect(type(of: group) != nil)

        let behavior = TabCustomizationBehavior.automatic
        #expect(behavior == .automatic)

        var customization = TabViewCustomization()
        #expect(customization != nil)
    }

    @Test("TableColumnCustomization, TableColumnCustomizationBehavior, TableColumnForEach")
    @MainActor
    func testTableColumns() {
        let colCustomization = TableColumnCustomization.automatic
        #expect(colCustomization == .automatic)

        let behavior = TableColumnCustomizationBehavior.automatic
        #expect(behavior == .automatic)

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
        #expect(forEachCol.data.count == 2)
    }
}
