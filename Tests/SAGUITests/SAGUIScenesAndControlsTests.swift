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

    @MainActor
    @Test func labelAndDividerComposition() {
        let label = Label("User Profile", systemImage: "person.circle")
        let _ = label.body

        let divider = Divider()
        #expect(divider.body == Rectangle())
    }

    @MainActor
    @Test func textFieldBindingMutation() {
        var inputString = "initial"
        let binding = Binding(
            get: { inputString },
            set: { inputString = $0 }
        )

        let _ = TextField("Search", text: binding, prompt: Text("Type query..."))
        #expect(binding.wrappedValue == "initial")

        binding.wrappedValue = "updated query"
        #expect(inputString == "updated query")
    }

    @MainActor
    @Test func scrollViewAndListComposition() {
        let scroll = ScrollView(.horizontal, showsIndicators: false) {
            HStack {
                Text("Item 1")
                Text("Item 2")
            }
        }
        #expect(scroll.axes == .horizontal)
        #expect(!scroll.showsIndicators)

        let list = List {
            Text("Row 1")
            Text("Row 2")
            Text("Row 3")
        }
        #expect(list.body.axes == .vertical)
    }
}
