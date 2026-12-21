import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("PrimitiveButtonStyle, SliderTicks, and PreviewProvider Tests")
@MainActor
struct PrimitiveButtonAndSliderTicksTests {

    // 1. PrimitiveButtonStyle & PrimitiveButtonStyleConfiguration
    struct MyPrimitiveButtonStyle: PrimitiveButtonStyle {
        func makeBody(configuration: PrimitiveButtonStyleConfiguration) -> some View {
            Button(action: { configuration.trigger() }) {
                configuration.label
            }
        }
    }

    final class TriggerBox: @unchecked Sendable {
        var triggered = false
    }

    @Test("PrimitiveButtonStyle and Configuration trigger")
    func primitiveButtonStyleBasics() {
        let box = TriggerBox()
        let config = PrimitiveButtonStyleConfiguration(
            label: AnyView(Text("Click Me")),
            trigger: { box.triggered = true }
        )

        let style = MyPrimitiveButtonStyle()
        let body = style.makeBody(configuration: config)
        #expect(body != nil)

        config.trigger()
        #expect(box.triggered)
    }

    // 2. SliderTick, SliderTickContent & SliderTickBuilder
    struct CustomSliderTicks: SliderTickContent {
        var body: some SliderTickContent {
            SliderTick(at: 0.0)
            SliderTick(at: 0.5)
            SliderTick(at: 1.0)
        }
    }

    @Test("SliderTick and SliderTickBuilder composition")
    func sliderTicksBasics() {
        let tick = SliderTick(at: 0.25)
        #expect(tick.value == 0.25)

        let ticks = CustomSliderTicks()
        #expect(ticks.body != nil)
    }

    // 3. PreviewProvider protocol
    struct MyView_Previews: PreviewProvider {
        static var previews: some View {
            Text("Preview View")
        }
    }

    @Test("PreviewProvider protocol compliance")
    func previewProviderBasics() {
        let preview = MyView_Previews.previews
        #expect(preview != nil)
    }
}
