import Testing
import Foundation
@testable import AtomicCore
@testable import AtomicUI
#if canImport(AppKit)
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
#endif

@Suite("Limited Availability and AppKit Extensions Batch 62 Tests")
@MainActor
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
        _ = type(of: scene.body)

        let colStorage = LimitedAvailabilityTableColumnContentStorageBase<RowItem, ItemComparator>()
        let col = LimitedAvailabilityTableColumnContent<RowItem, ItemComparator>(storage: colStorage)
        #expect(col.storage.id != nil)

        let toolbar = ToolbarContentBuilder.buildLimitedAvailability(ToolbarItem(placement: .status) { Text("a") })
        #expect(toolbar._entries()?.map(\.placement) == [.status])

        let widget = LimitedAvailabilityWidget()
        _ = type(of: widget.body)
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
        _ = type(of: marked.body)

        let minLabel = MinimumValueLabel(title: "0")
        _ = type(of: minLabel.body)

        let maxLabel = MaximumValueLabel(title: "100")
        _ = type(of: maxLabel.body)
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
