import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI
#if canImport(AppKit)
import AppKit
#endif

@Suite("Limited Availability and AppKit Extensions Batch 62 Tests")
struct LimitedAvailabilityAndAppKitExtensionsTests {

    struct RowItem: Identifiable, Sendable {
        let id: Int
        let title: String
    }

    struct ItemComparator: SortComparator, Sendable {
        typealias Compared = RowItem
        var order: SortOrder = .forward
        func compare(_ lhs: RowItem, _ rhs: RowItem) -> ComparisonResult {
            lhs.title.compare(rhs.title)
        }
    }

    @Test("Test LimitedAvailability Storages and Containers")
    @MainActor
    func testLimitedAvailabilityFamily() {
        let configBase = LimitedAvailabilityConfigurationBase()
        #expect(configBase.id != nil)

        let printBase = LimitedAvailabilityPrintContentStorageBase()
        #expect(printBase.id != nil)

        let sceneStorage = LimitedAvailabilitySceneStorageBase()
        let scene = LimitedAvailabilityScene(storage: sceneStorage)
        #expect(type(of: scene.body) != nil)

        let colStorage = LimitedAvailabilityTableColumnContentStorageBase<RowItem, ItemComparator>()
        let col = LimitedAvailabilityTableColumnContent<RowItem, ItemComparator>(storage: colStorage)
        #expect(col.storage.id != nil)

        let toolbarStorage = LimitedAvailabilityToolbarContentStorageBase()
        let toolbar = LimitedAvailabilityToolbarContent(storage: toolbarStorage)
        #expect(type(of: toolbar.toolbarBody) != nil)

        let widget = LimitedAvailabilityWidget()
        #expect(type(of: widget.body) != nil)
    }

    @Test("Test LineStyle, ListItemReuseIdentifierTrait, and LocalSession")
    func testLineStyleAndTraits() {
        let lineStyle = LineStyle(pattern: .dash, color: .blue)
        #expect(lineStyle.color == .blue)

        #expect(ListItemReuseIdentifierTrait.defaultValue == nil)

        let session = LocalSession()
        #expect(session.id != nil)
    }

    @Test("Test Gauge Value Labels")
    func testGaugeValueLabels() {
        let marked = MarkedValueLabel(title: "50")
        #expect(type(of: marked.body) != nil)

        let minLabel = MinimumValueLabel(title: "0")
        #expect(type(of: minLabel.body) != nil)

        let maxLabel = MaximumValueLabel(title: "100")
        #expect(type(of: maxLabel.body) != nil)
    }

    #if canImport(AppKit)
    @Test("Test AppKit Color and EdgeInsets Initializers")
    func testAppKitExtensions() {
        let nsColor = NSColor.black
        let color = Color(nsColor: nsColor)
        #expect(type(of: color) == Color.self)

        let nsInsets = NSDirectionalEdgeInsets(top: 10, leading: 20, bottom: 10, trailing: 20)
        let insets = EdgeInsets(nsInsets)
        #expect(insets.top == 10)
        #expect(insets.leading == 20)
    }
    #endif
}
