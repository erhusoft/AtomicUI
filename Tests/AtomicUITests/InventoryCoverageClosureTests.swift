#if os(macOS)
import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct SampleItem: Identifiable, Sendable {
    let id: Int
    let name: String
}

private struct CustomControlGroupStyle: ControlGroupStyle {
    func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        configuration.content
    }
}

private struct CustomDisclosureStyle: DisclosureGroupStyle {
    func makeBody(configuration: DisclosureGroupStyleConfiguration) -> some View {
        VStack {
            configuration.label
            if configuration.isExpanded { configuration.content }
        }
    }
}

private struct CustomProgressStyle: ProgressViewStyle {
    func makeBody(configuration: ProgressViewStyleConfiguration) -> some View {
        Text("\(Int((configuration.fractionCompleted ?? 0) * 100))%")
    }
}

private struct SamplePreview: _PreviewProvider {
    static var previews: some View { Text("Preview") }
}

private struct SamplePreviewLocator: _PreviewProviderLocator {}

@MainActor @Suite struct InventoryCoverageClosureTests {
    @Test func accessibilityEnumsAndScrollLimitBehaviors() {
        #expect(AccessibilityAdjustmentDirection.increment != .decrement)
        #expect(AccessibilityLabeledPairRole.label != .content)
        #expect(ViewAlignedScrollTargetBehavior.LimitBehavior.automatic != .always)
        #expect(ViewAlignedScrollTargetBehavior.LimitBehavior.alwaysByOne != .never)
        let scrollCtx = _ScrollTargetBehaviorEnvironmentContext()
        _ = scrollCtx
    }

    @Test func asyncImagePhaseCoversEmptySuccessAndFailure() {
        let empty = AsyncImagePhase.empty
        #expect(empty.image == nil && empty.error == nil)

        let success = AsyncImagePhase.success(Image(systemName: "star"))
        #expect(success.image != nil && success.error == nil)

        struct DummyError: Error {}
        let failure = AsyncImagePhase.failure(DummyError())
        #expect(failure.image == nil && failure.error != nil)
    }

    @Test func controlDisclosureProgressAndToggleStyleProtocolsAndConfigurations() {
        let cgStyle = CustomControlGroupStyle()
        let cgBody = cgStyle.makeBody(configuration: ControlGroupStyleConfiguration(content: ControlGroupStyleConfiguration.Content(Text("A"))))
        _ = cgBody

        let dgStyle = CustomDisclosureStyle()
        let dgConfig = DisclosureGroupStyleConfiguration(
            isExpanded: true,
            content: DisclosureGroupStyleConfiguration.Content(Text("Body")),
            label: DisclosureGroupStyleConfiguration.Label(Text("More"))
        )
        _ = dgStyle.makeBody(configuration: dgConfig)

        let pvStyle = CustomProgressStyle()
        let pvConfig = ProgressViewStyleConfiguration(fractionCompleted: 0.75)
        #expect(pvConfig.fractionCompleted == 0.75)
        _ = pvStyle.makeBody(configuration: pvConfig)

        var flag = false
        let toggleConfig = ToggleStyleConfiguration(
            isOn: Binding(get: { flag }, set: { flag = $0 }),
            label: ToggleStyleConfiguration.Label(Text("Enable"))
        )
        toggleConfig.isOn = true
        #expect(flag)
    }

    @Test func buildersTablesTabsSliderTicksAndInternalStyles() {
        let builtScene = SceneBuilder.buildBlock(WindowGroup("Main") { Text("Hi") })
        _ = builtScene

        let col0 = TableColumn<SampleItem, Text>("ID") { Text("\($0.id)") }
        let col1 = TableColumn<SampleItem, Text>("Name") { Text($0.name) }
        let tupleCols = TableColumnBuilder<SampleItem>.buildBlock(col0, col1)
        #expect(type(of: tupleCols) == TupleTableColumnContent<SampleItem, TableColumn<SampleItem, Text>, TableColumn<SampleItem, Text>>.self)

        let row0 = TableRow(SampleItem(id: 1, name: "A"))
        let row1 = TableRow(SampleItem(id: 2, name: "B"))
        let tupleRows = TableRowBuilder<SampleItem>.buildBlock(row0, row1)
        #expect(type(of: tupleRows) == TupleTableRowContent<SampleItem, TableRow<SampleItem>, TableRow<SampleItem>>.self)

        let tick0 = SliderTick(at: 0.0)
        let tick1 = SliderTick(at: 1.0)
        let tupleTicks = SliderTickBuilder.buildBlock(tick0, tick1)
        #expect(type(of: tupleTicks) == TupleSliderTickContent<SliderTick, SliderTick>.self)
        let eachTicks = SliderTickContentForEach([0.0, 0.5, 1.0]) { SliderTick(at: $0) }
        #expect(eachTicks.data.count == 3)

        let tab = AnyTabContent()
        _ = tab

        _ = ControlWidgetConfigurationBuilder.self
        _ = ControlWidgetTemplateBuilder.self
        _ = _ButtonGesture.self
        _ = _ContextMenuTableRowModifier<SampleItem>.self
        _ = _ContextMenuPreviewTableRowModifier<SampleItem>.self
        _ = _MenuButtonStyleConfiguration()
        _ = _TexturedPullDownMenuButtonStyle()
        _ = __UniversalListStyle()
        _ = _ResolvedCommands.self
        _ = SamplePreview.previews
        _ = SamplePreviewLocator()

        // Environment & Preference writing modifiers from AtomicCore
        let envView = Text("Env").environment(\.isEnabled, false)
        let prefView = Text("Pref").preference(key: NavigationTitleKey.self, value: "Title")
        _ = (envView, prefView)
    }
}
#endif
