#if os(macOS)
import AppKit
import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Box: @unchecked Sendable {
    var date: Date
    init(_ date: Date) { self.date = date }
}

private let calendar = Calendar.current

private func day(_ year: Int, _ month: Int, _ day: Int, _ hour: Int = 8, _ minute: Int = 30) -> Date {
    calendar.date(from: DateComponents(year: year, month: month, day: day, hour: hour, minute: minute))!
}

private struct Picker: View {
    let box: Box
    var components: DatePickerComponents = [.date, .hourAndMinute]
    var range: ClosedRange<Date>?
    @State private var date: Date

    init(box: Box, components: DatePickerComponents = [.date, .hourAndMinute], range: ClosedRange<Date>? = nil) {
        self.box = box
        self.components = components
        self.range = range
        _date = State(initialValue: box.date)
    }

    var body: some View {
        let binding = Binding(get: { date }, set: { date = $0; box.date = $0 })
        if let range {
            DatePicker("When", selection: binding, in: range, displayedComponents: components)
        } else {
            DatePicker("When", selection: binding, displayedComponents: components)
        }
    }
}

@MainActor @Suite(.serialized) struct DatePickerInteractionTests {
    /// The date picker of AppKit in `screen`.
    private func picker<Content: View>(in screen: Screen<Content>) throws -> AppKit.NSDatePicker {
        func find(_ view: AppKit.NSView) -> AppKit.NSDatePicker? {
            view as? AppKit.NSDatePicker ?? view.subviews.lazy.compactMap(find).first
        }
        return try #require(find(screen.hosting))
    }

    /// Chooses `date` as someone does in the picker.
    private func choose(_ date: Date, in picker: AppKit.NSDatePicker) {
        picker.dateValue = date
        picker.sendAction(picker.action, to: picker.target)
    }

    @Test func itShowsTheDateBesideItsLabel() throws {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box), width: 320, height: 360)
        let picker = try picker(in: screen)
        #expect(screen.strings.contains("When"))
        #expect(picker.dateValue == box.date)
        #expect(picker.datePickerStyle == .textFieldAndStepper)
        #expect(picker.datePickerElements == [.yearMonthDay, .hourMinute])
        let onlyTime = Screen(Picker(box: box, components: .hourAndMinute), width: 320, height: 360)
        #expect(try self.picker(in: onlyTime).datePickerElements == .hourMinute)
    }

    @Test func eachStyleIsOneOfThePickers() throws {
        let box = Box(day(2027, 1, 15))
        let calendar = Screen(Picker(box: box, components: .date).datePickerStyle(.graphical), width: 320, height: 360)
        #expect(try picker(in: calendar).datePickerStyle == .clockAndCalendar)
        let field = Screen(Picker(box: box, components: .date).datePickerStyle(.field), width: 320, height: 360)
        #expect(try picker(in: field).datePickerStyle == .textField)
    }

    @Test func theDateChosenIsTheOneOfTheBinding() throws {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box), width: 320, height: 360)
        let picker = try picker(in: screen)
        choose(day(2027, 2, 3), in: picker)
        #expect(box.date == day(2027, 2, 3))
        screen.hosting.layout()
        #expect(try self.picker(in: screen) === picker)
        #expect(picker.dateValue == box.date)
    }

    @Test func aDateThatIsNotKeptGoesBack() throws {
        let kept = day(2027, 1, 15)
        let screen = Screen(DatePicker("When", selection: .constant(kept)), width: 320, height: 360)
        let picker = try picker(in: screen)
        choose(day(2027, 2, 3), in: picker)
        #expect(picker.dateValue == kept)
    }

    @Test func theRangeAndTheEnvironmentReachThePicker() throws {
        let box = Box(day(2027, 1, 15))
        let range = day(2027, 1, 10, 0, 0)...day(2027, 1, 18, 23, 59)
        let zone = try #require(TimeZone(identifier: "Asia/Tokyo"))
        let screen = Screen(
            Picker(box: box, range: range).disabled(true).controlSize(.small)
                .environment(\.locale, Locale(identifier: "ja_JP")).environment(\.timeZone, zone),
            width: 320, height: 360)
        let picker = try picker(in: screen)
        #expect(picker.minDate == range.lowerBound && picker.maxDate == range.upperBound)
        #expect(!picker.isEnabled && picker.controlSize == .small)
        #expect(picker.locale?.identifier == "ja_JP" && picker.timeZone == zone)
    }

    @Test func multiDatePickerTogglesMultipleDays() throws {
        final class MultiBox: @unchecked Sendable { var dates: Set<DateComponents> = [] }
        struct MultiHost: View {
            let box: MultiBox
            @State private var dates: Set<DateComponents> = []
            var body: some View {
                MultiDatePicker("Dates", selection: Binding(
                    get: { dates },
                    set: { dates = $0; box.dates = $0 }
                ))
            }
        }
        let box = MultiBox()
        let screen = Screen(MultiHost(box: box), width: 320, height: 360)
        try screen.click("10")
        try screen.click("15")
        #expect(box.dates.count == 2)
        #expect(box.dates.contains { $0.day == 10 })
        #expect(box.dates.contains { $0.day == 15 })
        // Clicking an already-selected day deselects it.
        try screen.click("10")
        #expect(box.dates.count == 1)
        #expect(!box.dates.contains { $0.day == 10 })
    }
}
#endif
