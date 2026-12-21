import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Gauge and Gauge Style Configuration Tests")
@MainActor
struct GaugeAndGaugeStyleTests {

    @Test("GaugeStyleConfiguration and DefaultGaugeStyle")
    func defaultGaugeStyleBasics() {
        let config = GaugeStyleConfiguration(
            currentValueLabel: AnyView(Text("50%")),
            minimumValueLabel: AnyView(Text("0%")),
            maximumValueLabel: AnyView(Text("100%"))
        )
        let style = DefaultGaugeStyle()
        let body = style.makeBody(configuration: config)
        #expect(body != nil)
    }

    @Test("AccessoryCircularCapacityGaugeStyle creation and body")
    func accessoryCircularCapacityGaugeStyleBasics() {
        let style = AccessoryCircularCapacityGaugeStyle()
        let config = GaugeStyleConfiguration(currentValueLabel: AnyView(Text("75%")))
        let body = style.makeBody(configuration: config)
        #expect(body != nil)
    }

    @Test("AccessoryCircularGaugeStyle creation and body")
    func accessoryCircularGaugeStyleBasics() {
        let style = AccessoryCircularGaugeStyle()
        let config = GaugeStyleConfiguration(currentValueLabel: AnyView(Text("80%")))
        let body = style.makeBody(configuration: config)
        #expect(body != nil)
    }

    @Test("AccessoryLinearCapacityGaugeStyle creation and body")
    func accessoryLinearCapacityGaugeStyleBasics() {
        let style = AccessoryLinearCapacityGaugeStyle()
        let config = GaugeStyleConfiguration(currentValueLabel: AnyView(Text("25%")))
        let body = style.makeBody(configuration: config)
        #expect(body != nil)
    }

    @Test("AccessoryLinearGaugeStyle creation and body")
    func accessoryLinearGaugeStyleBasics() {
        let style = AccessoryLinearGaugeStyle()
        let config = GaugeStyleConfiguration(currentValueLabel: AnyView(Text("40%")))
        let body = style.makeBody(configuration: config)
        #expect(body != nil)
    }

    @Test("LinearCapacityGaugeStyle creation and body")
    func linearCapacityGaugeStyleBasics() {
        let style = LinearCapacityGaugeStyle()
        let config = GaugeStyleConfiguration(currentValueLabel: AnyView(Text("60%")))
        let body = style.makeBody(configuration: config)
        #expect(body != nil)
    }
}
