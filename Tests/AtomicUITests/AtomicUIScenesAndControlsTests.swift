import Testing
import AtomicCore
@testable import AtomicUI

@Suite("AtomicUIScenesAndControlsTests")
struct AtomicUIScenesAndControlsTests {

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
                Text("Hello AtomicUI")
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
        #expect(divider.body == Color(white: 0.85).frame(height: 1))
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

    @MainActor
    @Test func sliderAndProgressViewBehavior() {
        var sliderVal = 0.5
        let binding = Binding(
            get: { sliderVal },
            set: { sliderVal = $0 }
        )

        let slider = Slider(value: binding, in: 0.0...10.0, step: 2.0) {
            Text("Volume")
        }
        slider.updateValue(5.1)
        // With step 2.0, nearest step to 5.1 from 0.0 is 6.0
        #expect(binding.wrappedValue == 6.0)

        slider.updateValue(15.0) // clamped to upperBound 10.0
        #expect(binding.wrappedValue == 10.0)

        let progress = ProgressView("Loading...", value: 45.0, total: 90.0)
        #expect(progress.fractionCompleted == 0.5)

        let indeterminate = ProgressView()
        #expect(indeterminate.fractionCompleted == nil)
    }

    @MainActor
    @Test func sectionAndNavigationStackComposition() {
        let section = Section("Header Title") {
            Text("Content 1")
            Text("Content 2")
        }
        #expect(section.header == Text("Header Title"))

        let nav = NavigationStack {
            List {
                NavigationLink("Details", destination: Text("Detail View"))
            }
        }
        let _ = nav.body
    }

    @MainActor
    @Test func stepperAndPickerBehavior() {
        var count = 5
        let countBinding = Binding(
            get: { count },
            set: { count = $0 }
        )

        let stepper = Stepper("Quantity", value: countBinding, in: 0...10, step: 2)
        stepper.increment()
        #expect(countBinding.wrappedValue == 7)

        stepper.increment()
        #expect(countBinding.wrappedValue == 9)

        stepper.increment() // 9 + 2 = 11 > 10, so clamped to 9
        #expect(countBinding.wrappedValue == 9)

        stepper.decrement()
        #expect(countBinding.wrappedValue == 7)

        var selection = "Red"
        let selBinding = Binding(
            get: { selection },
            set: { selection = $0 }
        )

        let picker = Picker("Color", selection: selBinding) {
            Text("Red")
            Text("Green")
            Text("Blue")
        }
        #expect(selBinding.wrappedValue == "Red")

        picker.select("Green")
        #expect(selBinding.wrappedValue == "Green")
        #expect(selection == "Green")

        // Test navigationTitle modifier chaining
        let titledView = Text("Hello").navigationTitle("Home Page")
        #expect(titledView.content == Text("Hello"))
    }

    @MainActor
    @Test func formMenuAndTabViewComposition() {
        let form = Form {
            Section("Account") {
                TextField("Username", text: Binding(get: { "user" }, set: { _ in }))
            }
        }
        #expect(form.body.axes == .vertical)

        let menu = Menu("Options") {
            Button("Action 1") {}
            Button("Action 2") {}
        }
        #expect(menu.label == Text("Options"))

        let tabView = TabView {
            Text("Tab 1").tabItem { Label("First", systemImage: "1.circle") }
            Text("Tab 2").tabItem { Label("Second", systemImage: "2.circle") }
        }
        let _ = tabView.body
    }
}
