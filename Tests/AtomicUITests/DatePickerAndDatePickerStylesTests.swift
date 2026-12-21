import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("DatePicker and DatePickerStyles Tests")
@MainActor
struct DatePickerAndDatePickerStylesTests {

    // 1. DatePickerComponents
    @Test("DatePickerComponents option set")
    func datePickerComponentsOptionSet() {
        let hourAndMinute = DatePickerComponents.hourAndMinute
        let date = DatePickerComponents.date
        let all: DatePickerComponents = [.hourAndMinute, .date]

        #expect(all.contains(hourAndMinute))
        #expect(all.contains(date))
        #expect(!hourAndMinute.contains(date))
    }

    // 2. DatePicker initialization and view structure
    @Test("DatePicker basic initialization")
    func datePickerBasicInit() {
        var selectedDate = Date(timeIntervalSince1970: 0)
        let binding = Binding(get: { selectedDate }, set: { selectedDate = $0 })

        let picker = DatePicker(
            "Select Date",
            selection: binding,
            displayedComponents: [.date, .hourAndMinute]
        )

        #expect(picker.displayedComponents == [.date, .hourAndMinute])
        #expect(type(of: picker.body) == AnyView.self)
    }

    // 3. MultiDatePicker initialization
    @Test("MultiDatePicker basic initialization")
    func multiDatePickerBasicInit() {
        var dates: Set<DateComponents> = []
        let binding = Binding(get: { dates }, set: { dates = $0 })

        let picker = MultiDatePicker("Select Dates", selection: binding)
        #expect(type(of: picker.body) == AnyView.self)
    }

    // 4. DatePickerStyles
    @Test("DatePickerStyles conformance and configuration")
    func datePickerStylesConformance() {
        let defaultStyle = DefaultDatePickerStyle()
        let compactStyle = CompactDatePickerStyle()
        let graphicalStyle = GraphicalDatePickerStyle()
        let wheelStyle = WheelDatePickerStyle()
        let fieldStyle = FieldDatePickerStyle()
        let stepperStyle = StepperFieldDatePickerStyle()

        let config = DatePickerStyleConfiguration()
        #expect(type(of: defaultStyle.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: compactStyle.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: graphicalStyle.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: wheelStyle.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: fieldStyle.makeBody(configuration: config)) == AnyView.self)
        #expect(type(of: stepperStyle.makeBody(configuration: config)) == AnyView.self)
    }

    // 5. View modifier datePickerStyle
    @Test("View datePickerStyle modifier")
    func viewDatePickerStyleModifier() {
        var selectedDate = Date()
        let binding = Binding(get: { selectedDate }, set: { selectedDate = $0 })

        let view = DatePicker("Event Date", selection: binding)
            .datePickerStyle(.graphical)

        #expect(view != nil)
    }

    // 6. _DatePickerStyleLabel
    @Test("_DatePickerStyleLabel basics")
    func datePickerStyleLabelBasics() {
        let label = _DatePickerStyleLabel()
        #expect(type(of: label.body) == AnyView.self)
    }
}
