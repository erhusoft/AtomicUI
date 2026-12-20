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
    private func shown(_ date: Date) -> (date: String, time: String) {
        (date.formatted(date: .numeric, time: .omitted), date.formatted(date: .omitted, time: .shortened))
    }

    @Test func itShowsTheDateAndTimeAsPeopleReadThem() {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box), width: 320, height: 360)
        let expected = shown(box.date)
        #expect(screen.strings.contains("When"))
        #expect(screen.strings.contains(expected.date) && screen.strings.contains(expected.time))
        #expect(!screen.strings.contains { $0.contains("+0000") })
        let onlyTime = Screen(Picker(box: box, components: .hourAndMinute), width: 320, height: 360)
        #expect(!onlyTime.strings.contains(expected.date) && onlyTime.strings.contains(expected.time))
    }

    @Test func graphicalDatePickerShowsTheCalendarInlineAndUpdatesTheSelection() throws {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box, components: .date).datePickerStyle(.graphical), width: 320, height: 360)
        #expect(screen.strings.contains(box.date.formatted(.dateTime.month(.wide).year())))
        try screen.click("20")
        #expect(box.date == day(2027, 1, 20))
        #expect(screen.strings.contains("21"))
    }

    @Test func aDayChosenInTheCalendarKeepsTheTime() throws {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box), width: 320, height: 360)
        try screen.click(shown(box.date).date)
        let month = box.date.formatted(.dateTime.month(.wide).year())
        #expect(screen.strings.contains(month))
        try screen.click("20")
        #expect(box.date == day(2027, 1, 20))
        #expect(screen.strings.contains(shown(box.date).date))
    }

    @Test func theCalendarTurnsItsMonths() throws {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box), width: 320, height: 360)
        try screen.click(shown(box.date).date)
        try screen.click("›")
        #expect(screen.strings.contains(day(2027, 2, 1).formatted(.dateTime.month(.wide).year())))
        try screen.click("3")
        #expect(box.date == day(2027, 2, 3))
        try screen.click(shown(box.date).date)
        try screen.click("‹")
        try screen.click("‹")
        #expect(screen.strings.contains(day(2026, 12, 1).formatted(.dateTime.month(.wide).year())))
    }

    @Test func theTimeStepsItsHoursAndMinutes() throws {
        let box = Box(day(2027, 1, 15, 23, 59))
        let screen = Screen(Picker(box: box), width: 320, height: 360)
        try screen.click(shown(box.date).time)
        let pluses = screen.texts.filter { $0.string == "+" }.sorted { $0.y < $1.y }
        try #require(pluses.count == 2)
        screen.click(x: pluses[1].x + 2, y: pluses[1].y + 2)
        // The minutes go round without changing the hour or the day.
        #expect(box.date == day(2027, 1, 15, 23, 0))
        screen.click(x: pluses[0].x + 2, y: pluses[0].y + 2)
        #expect(box.date == day(2027, 1, 15, 0, 0))
    }

    @Test func daysOutsideTheRangeCannotBeChosen() throws {
        let box = Box(day(2027, 1, 15))
        let screen = Screen(Picker(box: box, range: day(2027, 1, 10, 0, 0)...day(2027, 1, 18, 23, 59)),
                            width: 320, height: 360)
        try screen.click(shown(box.date).date)
        try screen.click("25")
        #expect(box.date == day(2027, 1, 15))
        try screen.click("12")
        #expect(box.date == day(2027, 1, 12))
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
