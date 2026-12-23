import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("Button Styles, Circular Gauge, and Window Placement Tests")
@MainActor
struct ButtonStylesAndScenesTests {

    @Test("AccessoryBar and Card Button styles")
    func buttonStylesBasics() {
        let actionStyle = AccessoryBarActionButtonStyle()
        let barStyle = AccessoryBarButtonStyle()
        let cardStyle = CardButtonStyle()

        #expect(type(of: actionStyle) == AccessoryBarActionButtonStyle.self)
        #expect(type(of: barStyle) == AccessoryBarButtonStyle.self)
        #expect(type(of: cardStyle) == CardButtonStyle.self)
    }

    @Test("CircularGaugeStyle creation and makeBody")
    func circularGaugeStyleBasics() {
        let style = CircularGaugeStyle()
        let config = GaugeStyleConfiguration(
            value: 0.5,
            currentValueLabel: AnyView(Text("50%")),
            minimumValueLabel: AnyView(Text("0")),
            maximumValueLabel: AnyView(Text("100")),
            label: AnyView(Text("Battery"))
        )
        let body = style.makeBody(configuration: config)
        _ = type(of: body)
    }

    @Test("WindowPlacement and WindowPlacementContext")
    func windowPlacementBasics() {
        let context = WindowPlacementContext()
        #expect(type(of: context) == WindowPlacementContext.self)

        let placement = WindowPlacement()
        #expect(type(of: placement) == WindowPlacement.self)
    }

    @Test("AlertScene, BackgroundTask, AssistiveAccess, ContentHoverEffect")
    @MainActor
    func scenesAndEffectsBasics() {
        let alertScene = AlertScene("Alert", isPresented: .constant(false)) { Button("OK") {} }
        #expect(alertScene.title == Text("Alert"))

        let task = BackgroundTask()
        #expect(type(of: task) == BackgroundTask.self)

        let access = AssistiveAccess()
        #expect(type(of: access) == AssistiveAccess.self)

        let hoverEffect = ContentHoverEffect()
        #expect(type(of: hoverEffect) == ContentHoverEffect.self)
    }
}
