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
        #expect(body is AnyView)

        let view = Text("Group View").controlGroupStyle(.automatic)
        #expect(view != nil)
    }

    @Test
    func testAutomaticDisclosureGroupStyle() {
        let style = AutomaticDisclosureGroupStyle()
        let config = DisclosureGroupStyleConfiguration(
            isExpanded: true,
            content: DisclosureGroupStyleConfiguration.Content(Text("Inner Content")),
            label: DisclosureGroupStyleConfiguration.Label(Text("Header Title"))
        )

        #expect(config.isExpanded)

        let body = style.makeBody(configuration: config)
        #expect(body is AnyView)

        let view = Text("Disclosure Container").disclosureGroupStyle(.automatic)
        #expect(view != nil)
    }
}
