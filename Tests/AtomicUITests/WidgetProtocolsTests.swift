import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Widget and WidgetBundle Protocols Tests")
struct WidgetProtocolsTests {

    struct MySingleWidget: Widget {
        var body: some WidgetConfiguration {
            EmptyWidgetConfiguration()
        }
    }

    struct MyWidgetBundle: WidgetBundle {
        var body: some Widget {
            MySingleWidget()
        }
    }

    struct MultiWidgetBundle: WidgetBundle {
        @WidgetBundleBuilder
        var body: some Widget {
            MySingleWidget()
            MySingleWidget()
        }
    }

    @Test("Widget and EmptyWidgetConfiguration basics")
    @MainActor
    func widgetBasics() {
        let widget = MySingleWidget()
        let config = widget.body
        #expect(type(of: config) == EmptyWidgetConfiguration.self)

        let inputs = _WidgetInputs()
        let outputs = _WidgetOutputs()
        #expect(type(of: inputs) == _WidgetInputs.self)
        #expect(type(of: outputs) == _WidgetOutputs.self)
    }

    @Test("WidgetBundle and WidgetBundleBuilder")
    func widgetBundleBasics() {
        let bundle = MyWidgetBundle()
        #expect(type(of: bundle.body) == MySingleWidget.self)

        let multiBundle = MultiWidgetBundle()
        #expect(type(of: multiBundle.body) != nil)

        let markerTest = _LimitedAvailabilityWidgetMarkerTest()
        #expect(markerTest.isMarker)
    }

    struct _LimitedAvailabilityWidgetMarkerTest: _LimitedAvailabilityWidgetMarker {
        var isMarker: Bool { true }
    }
}
