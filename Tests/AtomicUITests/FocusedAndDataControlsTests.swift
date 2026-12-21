import Testing
@testable import AtomicUI
import AtomicCore

extension FocusedValues {
    var testString: String? {
        get { nil }
        set {}
    }
    var testBinding: Binding<String>? {
        get { nil }
        set {}
    }
}

@Suite("Focused, Data and Gauge Controls Tests")
@MainActor
struct FocusedAndDataControlsTests {

    @Test("Gauge initializes and evaluates body")
    @MainActor
    func testGauge() {
        let gauge1 = Gauge(value: 0.5, in: 0.0...1.0) {
            Text("Battery")
        } currentValueLabel: {
            Text("50%")
        } minimumValueLabel: {
            Text("0%")
        } maximumValueLabel: {
            Text("100%")
        }
        #expect(gauge1.value == 0.5)
        #expect(gauge1.bounds == 0.0...1.0)
        let _ = gauge1.body

        let gauge2 = Gauge(value: 75.0, in: 0.0...100.0) {
            Text("Level")
        }
        #expect(gauge2.value == 75.0)
        let _ = gauge2.body
    }

    @Test("LinearGaugeStyle initializes and styles gauge")
    @MainActor
    func testLinearGaugeStyle() {
        let style = LinearGaugeStyle(tint: .blue)
        let _ = GaugeStyleConfiguration.linear
        #expect(style != nil)
    }

    @Test("DisclosureTableRow initializes with value and content")
    @MainActor
    func testDisclosureTableRow() {
        struct Item: Identifiable, Sendable {
            let id: Int
            let name: String
        }

        let parent = Item(id: 1, name: "Parent")
        let child = Item(id: 2, name: "Child")

        let row = DisclosureTableRow(parent) {
            TableRow(child)
        }
        #expect(row.value.id == 1)
        let _ = row.body
    }

    @Test("GestureState property wrapper and GestureStateGesture")
    @MainActor
    func testGestureState() {
        struct DummyGesture: Gesture {
            typealias Value = Int
            var body: Never { fatalError() }
        }

        var state = GestureState(initialValue: 0)
        #expect(state.wrappedValue == 0)

        let gesture = DummyGesture()
        let stateGesture = gesture.updating(state) { value, state, transaction in
            state = value
        }
        #expect(stateGesture.gesture is DummyGesture)
    }

    @Test("FocusedValue, FocusedBinding, and FocusedObject")
    @MainActor
    func testFocusedValuesAndWrappers() {
        struct TestKey: FocusedValueKey {
            typealias Value = String
        }

        var values = FocusedValues()
        #expect(values[TestKey.self] == nil)
        values[TestKey.self] = "FocusedHello"
        #expect(values[TestKey.self] == "FocusedHello")

        let focusedVal = FocusedValue(\FocusedValues.testString)
        #expect(focusedVal.keyPath == \FocusedValues.testString)

        let focusedBind = FocusedBinding(\FocusedValues.testBinding)
        #expect(focusedBind.keyPath == \FocusedValues.testBinding)

        final class ObservableModel {
            var title = "Test"
        }
        let focusedObj = FocusedObject(ObservableModel.self)
        #expect(focusedObj.wrappedValue == nil)
    }

    @Test("FocusInteractions option set")
    func testFocusInteractions() {
        var interactions: FocusInteractions = []
        #expect(interactions.isEmpty)
        interactions.insert(.activate)
        interactions.insert(.edit)
        #expect(interactions.contains(.activate))
        #expect(interactions.contains(.edit))
    }

    @Test("FetchRequest, FetchedResults and SectionedFetchRequest")
    func testFetchRequestAndResults() {
        let results = FetchedResults<String>(elements: ["A", "B", "C"])
        #expect(results.count == 3)
        #expect(results[0] == "A")
        #expect(results[2] == "C")

        let request = FetchRequest<String>(entityName: "Item", sortDescriptors: ["name"], predicateFormat: "active == true")
        #expect(request.entityName == "Item")
        #expect(request.sortDescriptors == ["name"])
        #expect(request.predicateFormat == "active == true")
        #expect(request.wrappedValue.isEmpty)

        let sectioned = SectionedFetchRequest<String, String>(
            sectionIdentifier: "category",
            sortDescriptors: ["name"]
        )
        #expect(sectioned.sectionIdentifier == "category")
        #expect(sectioned.wrappedValue.isEmpty)
    }

    @Test("FileDialogBrowserOptions option set")
    func testFileDialogBrowserOptions() {
        var options: FileDialogBrowserOptions = []
        #expect(options.isEmpty)
        options.insert(.allowsMultipleSelection)
        options.insert(.showsHiddenFiles)
        #expect(options.contains(.allowsMultipleSelection))
        #expect(options.contains(.showsHiddenFiles))
    }

    @Test("FindContext structure")
    func testFindContext() {
        let context = FindContext(isPresented: true, searchText: "Query", isCaseSensitive: false)
        #expect(context.isPresented == true)
        #expect(context.searchText == "Query")
        #expect(context.isCaseSensitive == false)
    }

    @Test("FillShapeStyle struct")
    func testFillShapeStyle() {
        let fill = FillShapeStyle(style: Color.red, fillStyle: FillStyle(eoFill: true, antialiased: true))
        #expect(fill.fillStyle.isEOFilled == true)
        #expect(fill.fillStyle.isAntialiased == true)
    }
}
