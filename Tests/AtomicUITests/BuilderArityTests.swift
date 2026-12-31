import Testing
import AtomicCore
@testable import AtomicUI

private struct OneWidget: Widget {
    var body: some WidgetConfiguration { EmptyWidgetConfiguration() }
}

private struct FourWidgets: WidgetBundle {
    var body: some Widget {
        OneWidget()
        OneWidget()
        OneWidget()
        OneWidget()
    }
}

/// The builders take as many parts as Apple's: ten ticks, and any number of widgets.
@Suite struct BuilderArityTests {
    @Test func aSliderTakesTenTicks() {
        @SliderTickBuilder func ticks() -> some SliderTickContent {
            SliderTick(at: 0); SliderTick(at: 1); SliderTick(at: 2); SliderTick(at: 3); SliderTick(at: 4)
            SliderTick(at: 5); SliderTick(at: 6); SliderTick(at: 7); SliderTick(at: 8); SliderTick(at: 9)
        }
        let built = ticks()
        #expect(String(describing: type(of: built)).components(separatedBy: "TupleSliderTickContent").count - 1 == 9)
        #expect(type(of: SliderTickBuilder.buildBlock(SliderTick(at: 0), SliderTick(at: 1)))
            == TupleSliderTickContent<SliderTick, SliderTick>.self)
    }

    @Test @MainActor func aBundleTakesFourWidgets() {
        #expect(type(of: FourWidgets().body) == _TupleWidget<(OneWidget, OneWidget, OneWidget, OneWidget)>.self)
    }
}
