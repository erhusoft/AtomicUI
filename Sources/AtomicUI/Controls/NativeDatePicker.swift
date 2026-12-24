#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

/// The date picker of the Mac, which is AppKit's in every style: each part of the date is chosen with the keyboard or
/// the stepper, and its calendar opens under the field.
struct _NativeDatePicker: _RemoveGlobalActorIsolation, NSViewRepresentable {
    let selection: Binding<Date>
    let components: DatePickerComponents
    let bounds: _DateBounds
    let style: AppKit.NSDatePicker.Style
    /// Whether it is a row of a grouped form, where all but the smallest are as tall.
    let isInGroup: Bool

    @MainActor final class Coordinator: NSObject {
        var selection: Binding<Date>

        init(_ selection: Binding<Date>) { self.selection = selection }

        @objc func dateChanged(_ picker: AppKit.NSDatePicker) {
            selection.wrappedValue = picker.dateValue
            // Whoever keeps the date may have kept another one.
            if picker.dateValue != selection.wrappedValue { picker.dateValue = selection.wrappedValue }
        }
    }

    func makeCoordinator() -> Coordinator { Coordinator(selection) }

    func makeNSView(context: Context) -> AppKit.NSDatePicker {
        let picker = AppKit.NSDatePicker()
        // Taking the border away takes the bezel too.
        picker.isBordered = false
        picker.isBezeled = true
        picker.drawsBackground = false
        picker.target = context.coordinator
        picker.action = #selector(Coordinator.dateChanged(_:))
        return picker
    }

    func updateNSView(_ picker: AppKit.NSDatePicker, context: Context) {
        context.coordinator.selection = selection
        let environment = context.environment
        func set<Value: Equatable>(_ path: ReferenceWritableKeyPath<AppKit.NSDatePicker, Value>, _ value: Value) {
            if picker[keyPath: path] != value { picker[keyPath: path] = value }
        }
        set(\.datePickerStyle, style)
        set(\.presentsCalendarOverlay, style != .clockAndCalendar)
        var elements: AppKit.NSDatePicker.ElementFlags = []
        if components.contains(.date) { elements.insert(.yearMonthDay) }
        if components.contains(.hourAndMinute) { elements.insert(.hourMinute) }
        set(\.datePickerElements, elements)
        set(\.font, .monospacedDigitSystemFont(ofSize: AppKit.NSFont.systemFontSize(for: picker.controlSize), weight: .regular))
        set(\.locale, environment.locale)
        set(\.calendar, environment.calendar)
        set(\.timeZone, environment.timeZone)
        set(\.minDate, bounds.lower)
        set(\.maxDate, bounds.upper)
        set(\.dateValue, selection.wrappedValue)
    }

    func sizeThatFits(_ proposal: ProposedViewSize, nsView picker: AppKit.NSDatePicker, context: Context) -> CGSize? {
        var size = picker.intrinsicContentSize
        if isInGroup, style == .textFieldAndStepper { size.height = picker.controlSize == .mini ? 18 : 22 }
        return size
    }
}
#endif
