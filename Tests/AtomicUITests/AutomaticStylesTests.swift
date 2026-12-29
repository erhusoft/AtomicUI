import Testing
import AtomicCore
@testable import AtomicUI

@Suite("AutomaticStylesTests")
@MainActor
struct AutomaticStylesTests {

    @Test
    func testAutomaticControlGroupStyle() {
        let style = AutomaticControlGroupStyle()
        let config = ControlGroupStyleConfiguration(
            content: ControlGroupStyleConfiguration.Content(Text("Control Content"))
        )

        let body = style.makeBody(configuration: config)
        let hosting = NSHostingView(rootView: body)
        #expect(hosting.fittingSize.width > 0 && hosting.fittingSize.height > 0)

        let styled = NSHostingView(rootView: ControlGroup { Button("A") {}; Button("B") {} }.controlGroupStyle(.automatic))
        #expect(styled.fittingSize.width > 0 && styled.fittingSize.height > 0)
    }

    private struct TitledControlGroupStyle: ControlGroupStyle {
        func makeBody(configuration: Configuration) -> some View {
            VStack(spacing: 0) {
                configuration.label
                ControlGroup(configuration)
            }
        }
    }

    @Test
    func controlGroupStyleShowsTheLabel() {
        func height(_ view: some View) -> Double {
            NSHostingView(rootView: view.controlGroupStyle(TitledControlGroupStyle())).fittingSize.height
        }
        let named = height(ControlGroup { Text("One") } label: { Color.clear.frame(width: 10, height: 40) })
        let unnamed = height(ControlGroup { Text("One") })
        #expect(named == unnamed + 40)
    }

    @Test
    func testAutomaticDisclosureGroupStyle() {
        let style = AutomaticDisclosureGroupStyle()
        let config = DisclosureGroupStyleConfiguration(
            isExpanded: .constant(true),
            content: DisclosureGroupStyleConfiguration.Content(Text("Inner Content")),
            label: DisclosureGroupStyleConfiguration.Label(Text("Header Title"))
        )

        #expect(config.isExpanded)

        let body = style.makeBody(configuration: config)
        let hosting = NSHostingView(rootView: body)
        #expect(hosting.fittingSize.width > 0 && hosting.fittingSize.height > 0)

        let styled = NSHostingView(rootView: DisclosureGroup("Header Title") { Text("Inner Content") }.disclosureGroupStyle(.automatic))
        #expect(styled.fittingSize.width > 0 && styled.fittingSize.height > 0)
    }
}
