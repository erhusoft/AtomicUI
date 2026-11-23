import Testing
import SAGCore
@testable import SAGUI

@Suite("SAGUIScenesAndControlsTests")
struct SAGUIScenesAndControlsTests {

    struct TestApp: App {
        @MainActor
        var body: some Scene {
            WindowGroup("Test Window") {
                VStack {
                    Text("Inside Window")
                }
            }
        }
    }

    @MainActor
    @Test func appAndWindowGroupInstantiateHeadlessHost() {
        let _ = TestApp()
        let group = WindowGroup("Sample") {
            VStack {
                Text("Hello SAGUI")
            }
        }
        #expect(group.title == Text("Sample"))
    }

    @MainActor
    @Test func buttonActionAndStyleEvaluation() {
        var tapped = false
        let button = Button("Click Me") {
            tapped = true
        }

        #expect(!tapped)
        button.performAction()
        #expect(tapped)

        let body = button.body
        #expect(body.modifier.opacity == 1.0)
    }

    @MainActor
    @Test func toggleStateBindingMutation() {
        var storedValue = false
        let binding = Binding(
            get: { storedValue },
            set: { storedValue = $0 }
        )

        let toggle = Toggle("Notifications", isOn: binding)
        #expect(!binding.wrappedValue)

        toggle.toggle()
        #expect(binding.wrappedValue)
        #expect(storedValue)
    }
}
