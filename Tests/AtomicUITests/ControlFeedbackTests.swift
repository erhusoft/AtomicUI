import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore
import AtomicRender

@MainActor @Suite(.serialized) struct ControlFeedbackTests {
    private func checkFeedback<V: View>(_ screen: Screen<V>, for kind: RenderControl.Kind) throws {
        func bezel() -> (point: LayoutPoint, pressed: Bool)? {
            for item in screen.hosting.presentedItems {
                if case let .control(control)? = item.content, control.kind == kind {
                    return (LayoutPoint(x: item.frame.x + item.size.width / 2, y: item.frame.y + 4), control.isPressed)
                }
            }
            return nil
        }
        func highlights() -> Int {
            screen.hosting.presentedItems.count { if case .roundedRect? = $0.content { return true }; return false }
        }
        let host = try #require(screen.hosting.graphHost)
        let point = try #require(bezel()?.point)
        let initial = highlights()
        #expect(host.send(hoverAt: point))
        screen.settle()
        #expect(highlights() > initial)
        #expect(host.send(.down(point, time: 0)))
        screen.settle()
        #expect(bezel()?.pressed == true)
        let outside = LayoutPoint(x: -2, y: -2)
        #expect(host.send(.move(outside, time: 0.1)))
        screen.settle()
        #expect(bezel()?.pressed == false)
    }

    @Test func popupAndSteppersRespondToPointer() throws {
        try checkFeedback(Screen(Picker("Kind", selection: .constant(1)) {
            Text("One").tag(1)
        }), for: .popupButton)
        try checkFeedback(Screen(Stepper("Count", value: .constant(1))), for: .stepper)
        try checkFeedback(Screen(DatePicker("Date", selection: .constant(Date()), displayedComponents: .date)
            .datePickerStyle(.stepperField)), for: .stepper)
    }

    @Test func inlineOptionsAndDisclosureHighlightOnHover() throws {
        let screen = Screen(VStack {
            Picker("Kind", selection: .constant(1)) {
                Text("One").tag(1)
                Text("Two").tag(2)
            }
            .pickerStyle(.inline)
            DisclosureGroup("Show") { Text("Details") }
        })
        let host = try #require(screen.hosting.graphHost)
        for label in ["Two", "Show"] {
            let text = try #require(screen.texts.first { $0.string == label })
            let point = LayoutPoint(x: text.x + 2, y: text.y + 2)
            #expect(host.send(hoverAt: point))
            screen.settle()
            #expect(screen.hosting.presentedItems.contains { if case .roundedRect? = $0.content { return true }; return false })
            #expect(host.send(hoverAt: nil))
            screen.settle()
        }
    }
}
