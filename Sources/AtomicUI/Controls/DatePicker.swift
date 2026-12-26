import Foundation
@_spi(Host) import AtomicCore
#if os(macOS)
import class AppKit.NSDatePicker
#endif

// MARK: - DatePickerComponents

/// Components that a date picker can display (`SwiftUI.DatePickerComponents`).
public struct DatePickerComponents: OptionSet, Sendable, Hashable {
    public let rawValue: UInt

    public init(rawValue: UInt) {
        self.rawValue = rawValue
    }

    /// Displays the hour and minute components.
    public static let hourAndMinute = DatePickerComponents(rawValue: 1 << 0)

    /// Displays the date components (day, month, year).
    public static let date = DatePickerComponents(rawValue: 1 << 1)

    /// Displays all components (date and time).
    public static let all: DatePickerComponents = [.hourAndMinute, .date]
}

// MARK: - DatePickerStyleConfiguration

/// The properties of a date picker instance being styled (`SwiftUI.DatePickerStyleConfiguration`).
public struct DatePickerStyleConfiguration: @unchecked Sendable {
    public init() {}
}

// MARK: - DatePickerStyle Protocol

/// A type that specifies the appearance and interaction of all date pickers within a view hierarchy (`SwiftUI.DatePickerStyle`).
@MainActor @preconcurrency public protocol DatePickerStyle: Sendable {
    associatedtype Body: View
    typealias Configuration = DatePickerStyleConfiguration

    @ViewBuilder func makeBody(configuration: DatePickerStyleConfiguration) -> Self.Body
}

// MARK: - Standard DatePickerStyles

/// The default date picker style (`SwiftUI.DefaultDatePickerStyle`).
public struct DefaultDatePickerStyle: _RemoveGlobalActorIsolation, DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components in a compact popover or dropdown (`SwiftUI.CompactDatePickerStyle`).
public struct CompactDatePickerStyle: _RemoveGlobalActorIsolation, DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays an interactive calendar and clock widget (`SwiftUI.GraphicalDatePickerStyle`).
public struct GraphicalDatePickerStyle: _RemoveGlobalActorIsolation, DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components using scrolling wheels (`SwiftUI.WheelDatePickerStyle`).
public struct WheelDatePickerStyle: _RemoveGlobalActorIsolation, DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components as editable text fields (`SwiftUI.FieldDatePickerStyle`).
public struct FieldDatePickerStyle: _RemoveGlobalActorIsolation, DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components as editable fields with steppers (`SwiftUI.StepperFieldDatePickerStyle`).
public struct StepperFieldDatePickerStyle: _RemoveGlobalActorIsolation, DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

nonisolated extension DatePickerStyle where Self == DefaultDatePickerStyle {
    public static var automatic: DefaultDatePickerStyle { DefaultDatePickerStyle() }
}

nonisolated extension DatePickerStyle where Self == CompactDatePickerStyle {
    public static var compact: CompactDatePickerStyle { CompactDatePickerStyle() }
}

nonisolated extension DatePickerStyle where Self == GraphicalDatePickerStyle {
    public static var graphical: GraphicalDatePickerStyle { GraphicalDatePickerStyle() }
}

nonisolated extension DatePickerStyle where Self == WheelDatePickerStyle {
    public static var wheel: WheelDatePickerStyle { WheelDatePickerStyle() }
}

nonisolated extension DatePickerStyle where Self == FieldDatePickerStyle {
    public static var field: FieldDatePickerStyle { FieldDatePickerStyle() }
}

nonisolated extension DatePickerStyle where Self == StepperFieldDatePickerStyle {
    public static var stepperField: StepperFieldDatePickerStyle { StepperFieldDatePickerStyle() }
}

// MARK: - Environment & View Modifiers

struct DatePickerStyleKey: EnvironmentKey {
    static let defaultValue: any DatePickerStyle = DefaultDatePickerStyle()
}

extension EnvironmentValues {
    public var datePickerStyle: any DatePickerStyle {
        get { self[DatePickerStyleKey.self] }
        set { self[DatePickerStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the style for date pickers within this view hierarchy.
    public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View {
        environment(\.datePickerStyle, style)
    }
}

// MARK: - _DatePickerStyleLabel

/// A label used within date picker styling (`SwiftUI._DatePickerStyleLabel`).
public struct _DatePickerStyleLabel: _RemoveGlobalActorIsolation, View {
    public init() {}

    public var body: AnyView {
        AnyView(EmptyView())
    }
}

// MARK: - DatePicker

/// A control for choosing a date and a time (`SwiftUI.DatePicker`): AppKit's on the Mac. Elsewhere the date opens a
/// month calendar and the time opens steppers for its hours and minutes.
public struct DatePicker<Label: View>: _RemoveGlobalActorIsolation, View {
    public let label: Label
    public let selection: Binding<Date>
    public typealias Components = DatePickerComponents

    public let displayedComponents: DatePickerComponents
    private let bounds: _DateBounds
    @Environment(\.datePickerStyle) private var style
    #if os(macOS)
    @Environment(\._formLayout) private var form
    @Environment(\.controlSize) private var controlSize
    #else
    @State private var showsCalendar = false
    @State private var showsTime = false
    #endif

    private init(label: Label, selection: Binding<Date>, bounds: _DateBounds, components: DatePickerComponents) {
        self.label = label
        self.selection = selection
        self.bounds = bounds
        self.displayedComponents = components
    }

    public init(
        selection: Binding<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        self.init(label: label(), selection: selection, bounds: _DateBounds(), components: displayedComponents)
    }

    public init(
        selection: Binding<Date>,
        in range: ClosedRange<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        self.init(label: label(), selection: selection,
                  bounds: _DateBounds(lower: range.lowerBound, upper: range.upperBound), components: displayedComponents)
    }

    public init(
        selection: Binding<Date>,
        in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        self.init(label: label(), selection: selection, bounds: _DateBounds(lower: range.lowerBound),
                  components: displayedComponents)
    }

    public init(
        selection: Binding<Date>,
        in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute],
        @ViewBuilder label: () -> Label
    ) {
        self.init(label: label(), selection: selection, bounds: _DateBounds(upper: range.upperBound),
                  components: displayedComponents)
    }

    @Environment(\._isInMenu) private var isInMenu

    public var body: AnyView {
        if isInMenu { return AnyView(label._menuText()) }
        #if os(macOS)
        let kind: AppKit.NSDatePicker.Style = style is GraphicalDatePickerStyle ? .clockAndCalendar
            : style is FieldDatePickerStyle ? .textField : .textFieldAndStepper
        return AnyView(
            _LabeledControl(label._bodyLabel()) {
                _NativeDatePicker(selection: selection, components: displayedComponents, bounds: bounds, style: kind,
                                  isInGroup: form == .grouped)
                    ._controlBaseline(form == .grouped && kind != .clockAndCalendar ? (controlSize == .mini ? 13 : 16) : nil)
            }
            ._standardSpacing()
        )
        #else
        let selection = selection
        let bounds = bounds
        let showsCalendar = $showsCalendar
        let showsTime = $showsTime
        let date = selection.wrappedValue
        if style is GraphicalDatePickerStyle {
            return AnyView(VStack(alignment: .leading, spacing: 6) {
                _HideableLabel(label)
                if displayedComponents.contains(.date) {
                    _DatePickerCalendar(selection: selection, bounds: bounds, dismiss: {})
                }
                if displayedComponents.contains(.hourAndMinute) {
                    _DatePickerTime(selection: selection, bounds: bounds)
                }
            })
        }
        if style is FieldDatePickerStyle || style is StepperFieldDatePickerStyle {
            return AnyView(HStack(spacing: 6) {
                _HideableLabel(label)
                _DatePickerField(selection: selection, components: displayedComponents, bounds: bounds,
                                 showsStepper: style is StepperFieldDatePickerStyle)
            })
        }
        return AnyView(
            HStack(spacing: 6) {
                _HideableLabel(label)
                Spacer(minLength: 8)
                if displayedComponents.contains(.date) {
                    Button(date.formatted(date: .numeric, time: .omitted)) { showsCalendar.wrappedValue = true }
                        ._anchoredPopover(isPresented: showsCalendar) {
                            _DatePickerCalendar(selection: selection, bounds: bounds) {
                                showsCalendar.wrappedValue = false
                            }
                        }
                }
                if displayedComponents.contains(.hourAndMinute) {
                    Button(date.formatted(date: .omitted, time: .shortened)) { showsTime.wrappedValue = true }
                        ._anchoredPopover(isPresented: showsTime) {
                            _DatePickerTime(selection: selection, bounds: bounds)
                        }
                }
            }
        )
        #endif
    }
}

extension DatePicker where Label == Text {
    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, displayedComponents: displayedComponents) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, displayedComponents: displayedComponents) { Text(title) }
    }

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        in range: ClosedRange<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Date>,
        in range: ClosedRange<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(title) }
    }

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Date>,
        in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(title) }
    }

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Date>,
        in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.init(selection: selection, in: range, displayedComponents: displayedComponents) { Text(title) }
    }
}

/// A localized field commits a complete date, time or both while keeping the omitted components.
private struct _DatePickerField: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Date>
    let components: DatePickerComponents
    let bounds: _DateBounds
    let showsStepper: Bool
    @State private var draft: String?
    @State private var showsCalendar = false

    var body: some View {
        let formatter = DateFormatter()
        formatter.dateStyle = components.contains(.date) ? .short : .none
        formatter.timeStyle = components.contains(.hourAndMinute) ? .short : .none
        let input = Binding(
            get: { draft ?? formatter.string(from: selection.wrappedValue) },
            set: { draft = $0 })
        let calendarShown = $showsCalendar
        let draftBinding = $draft
        let field = TextField("Date", text: input)
            .onSubmit {
                defer { draft = nil }
                guard let draft, let parsed = formatter.date(from: draft) else { return }
                let calendar = formatter.calendar ?? .current
                let date = components.contains(.date) ? parsed : selection.wrappedValue
                let time = components.contains(.hourAndMinute) ? parsed : selection.wrappedValue
                let clock = calendar.dateComponents([.hour, .minute, .second], from: time)
                if let updated = calendar.date(bySettingHour: clock.hour ?? 0, minute: clock.minute ?? 0,
                                               second: clock.second ?? 0, of: date) {
                    selection.wrappedValue = bounds.clamped(updated)
                }
            }
            .simultaneousGesture(TapGesture().onEnded {
                if components.contains(.date) { calendarShown.wrappedValue = true }
            })
            ._anchoredPopover(isPresented: calendarShown) {
                _DatePickerCalendar(selection: Binding(
                    get: { selection.wrappedValue },
                    set: { selection.wrappedValue = $0; draftBinding.wrappedValue = nil }
                ), bounds: bounds) {
                    calendarShown.wrappedValue = false
                }
            }
        return HStack(spacing: 4) {
            field
            if showsStepper {
                Button("−") { step(-1) }
                Button("+") { step(1) }
            }
        }
    }

    private func step(_ amount: Int) {
        let component: Calendar.Component = components.contains(.date) ? .day : .minute
        if let updated = Calendar.current.date(byAdding: component, value: amount, to: selection.wrappedValue) {
            selection.wrappedValue = bounds.clamped(updated)
            draft = nil
        }
    }
}

/// The dates a picker may choose, either end open.
struct _DateBounds {
    var lower: Date?
    var upper: Date?

    func contains(_ date: Date) -> Bool {
        (lower.map { date >= $0 } ?? true) && (upper.map { date <= $0 } ?? true)
    }

    func clamped(_ date: Date) -> Date {
        var date = date
        if let lower, date < lower { date = lower }
        if let upper, date > upper { date = upper }
        return date
    }

    /// Whether some moment of the day that starts at `start` may be chosen.
    func allows(dayStarting start: Date, calendar: Calendar) -> Bool {
        let end = calendar.date(byAdding: .day, value: 1, to: start) ?? start
        return (lower.map { end > $0 } ?? true) && (upper.map { start <= $0 } ?? true)
    }
}

/// The month around the selection, a day of which can be chosen.
struct _DatePickerCalendar: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Date>
    let bounds: _DateBounds
    let dismiss: () -> Void
    /// How many months the calendar was turned from the one of the selection.
    @State private var turned = 0
    /// Whether the inline month/year selector is open instead of the day grid.
    @State private var pickingMonthYear = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let calendar = Calendar.current
        let palette = _ControlPalette(scheme)
        let faint = palette.secondaryText
        let selected = selection.wrappedValue
        let shown = calendar.date(byAdding: .month, value: turned, to: selected) ?? selected
        let first = calendar.date(from: calendar.dateComponents([.year, .month], from: shown)) ?? shown
        let length = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let blanks = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let cells = Array(repeating: 0, count: blanks) + Array(1...length)
        let rawSymbols = calendar.shortWeekdaySymbols
        let weekdays = (0..<7).map {
            let raw = rawSymbols[($0 + calendar.firstWeekday - 1) % 7]
            return String(raw.prefix(3)).uppercased()
        }
        let monthSymbols = calendar.shortMonthSymbols
        let shownMonth = calendar.component(.month, from: first)
        let column = GridItem(.fixed(30), spacing: 4)
        let turned = $turned
        let picking = $pickingMonthYear
        let isSelectedMonth = calendar.isDate(selected, equalTo: first, toGranularity: .month)
        let selectedDay = calendar.component(.day, from: selected)
        let now = Date()
        let isCurrentMonth = calendar.isDate(now, equalTo: first, toGranularity: .month)
        let currentDay = calendar.component(.day, from: now)
        let stepMonths = pickingMonthYear ? 12 : 1

        return VStack(spacing: 10) {
            HStack(spacing: 6) {
                Button {
                    picking.wrappedValue.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Text(first.formatted(.dateTime.month(.wide).year()))
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize()
                        Image(systemName: pickingMonthYear ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(palette.accent)
                    }
                }
                .buttonStyle(.plain)
                ._controlHoverHighlight()
                .layoutPriority(1)

                Spacer(minLength: 8)

                HStack(spacing: 14) {
                    Button("‹") { turned.wrappedValue -= stepMonths }
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(palette.accent)
                        .buttonStyle(.plain)
                        ._controlHoverHighlight()
                    Button("›") { turned.wrappedValue += stepMonths }
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(palette.accent)
                        .buttonStyle(.plain)
                        ._controlHoverHighlight()
                }
            }
            .padding(.horizontal, 4)

            if pickingMonthYear {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(72), spacing: 6), count: 3), spacing: 8) {
                    ForEach(Array(monthSymbols.enumerated()), id: \.offset) { index, name in
                        let monthNumber = index + 1
                        let isShown = monthNumber == shownMonth
                        Button {
                            turned.wrappedValue += (monthNumber - shownMonth)
                            picking.wrappedValue = false
                        } label: {
                            Text(name.capitalized)
                                .font(.system(size: 12, weight: isShown ? .semibold : .regular))
                                .foregroundColor(isShown ? .white : nil)
                                .frame(width: 72, height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(isShown ? palette.accent : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                        ._controlHoverHighlight()
                    }
                }
                .padding(.vertical, 6)
            } else {
                LazyVGrid(columns: Array(repeating: column, count: 7), spacing: 4) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { _, symbol in
                        Text(symbol)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(faint)
                            .frame(width: 30, height: 16)
                    }
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, number in
                        if number == 0 {
                            Color.clear.frame(width: 30, height: 30)
                        } else {
                            let start = calendar.date(byAdding: .day, value: number - 1, to: first) ?? first
                            let allowed = bounds.allows(dayStarting: start, calendar: calendar)
                            let isSelected = isSelectedMonth && number == selectedDay
                            let isToday = isCurrentMonth && number == currentDay
                            Button {
                                var parts = calendar.dateComponents([.year, .month, .day], from: start)
                                let time = calendar.dateComponents([.hour, .minute, .second], from: selected)
                                parts.hour = time.hour
                                parts.minute = time.minute
                                parts.second = time.second
                                selection.wrappedValue = bounds.clamped(calendar.date(from: parts) ?? start)
                                dismiss()
                            } label: {
                                Text("\(number)")
                                    .font(.system(size: 13, weight: (isSelected || isToday) ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .white : (!allowed ? faint : (isToday ? palette.accent : nil)))
                                    .frame(width: 28, height: 28)
                                    .background(
                                        Circle().fill(isSelected ? palette.accent : Color.clear)
                                    )
                                    .frame(width: 30, height: 30)
                            }
                            .buttonStyle(.plain)
                            ._controlHoverHighlight()
                            .disabled(!allowed)
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 258)
    }
}

/// Steppers for the hours and minutes of the selection. Each goes round without changing the rest of the date.
struct _DatePickerTime: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Date>
    let bounds: _DateBounds
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let calendar = Calendar.current
        let palette = _ControlPalette(scheme)
        let dark = scheme == .dark
        let cardFill = Color(white: dark ? 1 : 0, opacity: dark ? 0.06 : 0.04)
        let badgeBg = Color(white: dark ? 1 : 0, opacity: dark ? 0.10 : 0.08)
        let date = selection.wrappedValue
        let hour = calendar.component(.hour, from: date)
        let minute = calendar.component(.minute, from: date)

        func row(_ title: String, _ value: Int, _ component: Calendar.Component, _ count: Int) -> some View {
            func move(_ step: Int) {
                let current = selection.wrappedValue
                let now = calendar.component(component, from: current)
                let next = ((now + step) % count + count) % count
                var parts = calendar.dateComponents([.year, .month, .day, .hour, .minute, .second], from: current)
                if component == .hour { parts.hour = next } else { parts.minute = next }
                if let moved = calendar.date(from: parts) {
                    selection.wrappedValue = bounds.clamped(moved)
                }
            }
            return HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(palette.secondaryText)
                    .frame(width: 44, alignment: .leading)
                Text(String(format: "%02d", value))
                    .font(.system(size: 13, weight: .semibold, design: .monospaced))
                    .frame(width: 34, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(badgeBg))
                Spacer(minLength: 4)
                HStack(spacing: 4) {
                    Button("-") { move(-1) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                    Button("+") { move(1) }
                        .buttonStyle(.bordered)
                        .controlSize(.small)
                }
            }
        }

        return VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Image(systemName: "clock")
                    .font(.system(size: 16, weight: .medium))
                    .foregroundColor(palette.accent)
                Text(String(format: "%02d:%02d", hour, minute))
                    .font(.system(size: 20, weight: .semibold, design: .monospaced))
                    .lineLimit(1)
                    .fixedSize()
                Spacer(minLength: 6)
                Text(date.formatted(date: .omitted, time: .shortened))
                    .font(.system(size: 11))
                    .foregroundColor(palette.secondaryText)
                    .lineLimit(1)
                    .fixedSize()
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 8)
            .background(RoundedRectangle(cornerRadius: 8).fill(cardFill))

            VStack(alignment: .leading, spacing: 8) {
                row("Hour", hour, .hour, 24)
                row("Minute", minute, .minute, 60)
            }
        }
        .padding(10)
        .frame(width: 224)
    }
}

// MARK: - MultiDatePicker

/// A control for selecting multiple dates in a calendar (`SwiftUI.MultiDatePicker`).
public struct MultiDatePicker: _RemoveGlobalActorIsolation, View {
    public let title: Text
    public let selection: Binding<Set<DateComponents>>
    @Environment(\.labelsHidden) private var labelsHidden

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Set<DateComponents>>
    ) {
        self.title = Text(titleKey)
        self.selection = selection
    }

    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Set<DateComponents>>
    ) {
        self.title = Text(title)
        self.selection = selection
    }

    public var body: AnyView {
        AnyView(
            VStack(alignment: .leading, spacing: 6) {
                if !labelsHidden {
                    title
                }
                _MultiDatePickerCalendar(selection: selection)
            }
        )
    }
}

/// Interactive multi-date calendar grid sharing SwiftUI's graphical calendar design.
struct _MultiDatePickerCalendar: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Set<DateComponents>>
    @State private var turned = 0
    @State private var pickingMonthYear = false
    @Environment(\.colorScheme) private var scheme

    var body: some View {
        let calendar = Calendar.current
        let palette = _ControlPalette(scheme)
        let faint = palette.secondaryText
        let anchor = Date()
        let shown = calendar.date(byAdding: .month, value: turned, to: anchor) ?? anchor
        let first = calendar.date(from: calendar.dateComponents([.year, .month], from: shown)) ?? shown
        let shownYear = calendar.component(.year, from: first)
        let shownMonth = calendar.component(.month, from: first)
        let length = calendar.range(of: .day, in: .month, for: first)?.count ?? 30
        let blanks = (calendar.component(.weekday, from: first) - calendar.firstWeekday + 7) % 7
        let cells = Array(repeating: 0, count: blanks) + Array(1...length)
        let rawSymbols = calendar.shortWeekdaySymbols
        let weekdays = (0..<7).map {
            let raw = rawSymbols[($0 + calendar.firstWeekday - 1) % 7]
            return String(raw.prefix(3)).uppercased()
        }
        let monthSymbols = calendar.shortMonthSymbols
        let column = GridItem(.fixed(30), spacing: 4)
        let turned = $turned
        let picking = $pickingMonthYear
        let selection = selection
        let chosen = selection.wrappedValue
        let isCurrentMonth = calendar.isDate(anchor, equalTo: first, toGranularity: .month)
        let currentDay = calendar.component(.day, from: anchor)
        let stepMonths = pickingMonthYear ? 12 : 1

        func matchingEntry(day: Int) -> DateComponents? {
            chosen.first { $0.year == shownYear && $0.month == shownMonth && $0.day == day }
        }

        return VStack(spacing: 10) {
            HStack(spacing: 6) {
                Button {
                    picking.wrappedValue.toggle()
                } label: {
                    HStack(spacing: 5) {
                        Text(first.formatted(.dateTime.month(.wide).year()))
                            .font(.system(size: 13, weight: .semibold))
                            .lineLimit(1)
                            .fixedSize()
                        Image(systemName: pickingMonthYear ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(palette.accent)
                    }
                }
                .buttonStyle(.plain)
                ._controlHoverHighlight()
                .layoutPriority(1)

                Spacer(minLength: 8)

                HStack(spacing: 14) {
                    Button("‹") { turned.wrappedValue -= stepMonths }
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(palette.accent)
                        .buttonStyle(.plain)
                        ._controlHoverHighlight()
                    Button("›") { turned.wrappedValue += stepMonths }
                        .font(.system(size: 18, weight: .regular))
                        .foregroundColor(palette.accent)
                        .buttonStyle(.plain)
                        ._controlHoverHighlight()
                }
            }
            .padding(.horizontal, 4)

            if pickingMonthYear {
                LazyVGrid(columns: Array(repeating: GridItem(.fixed(72), spacing: 6), count: 3), spacing: 8) {
                    ForEach(Array(monthSymbols.enumerated()), id: \.offset) { index, name in
                        let monthNumber = index + 1
                        let isShown = monthNumber == shownMonth
                        Button {
                            turned.wrappedValue += (monthNumber - shownMonth)
                            picking.wrappedValue = false
                        } label: {
                            Text(name.capitalized)
                                .font(.system(size: 12, weight: isShown ? .semibold : .regular))
                                .foregroundColor(isShown ? .white : nil)
                                .frame(width: 72, height: 28)
                                .background(
                                    RoundedRectangle(cornerRadius: 6)
                                        .fill(isShown ? palette.accent : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                        ._controlHoverHighlight()
                    }
                }
                .padding(.vertical, 6)
            } else {
                LazyVGrid(columns: Array(repeating: column, count: 7), spacing: 4) {
                    ForEach(Array(weekdays.enumerated()), id: \.offset) { _, symbol in
                        Text(symbol)
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(faint)
                            .frame(width: 30, height: 16)
                    }
                    ForEach(Array(cells.enumerated()), id: \.offset) { _, number in
                        if number == 0 {
                            Color.clear.frame(width: 30, height: 30)
                        } else {
                            let existing = matchingEntry(day: number)
                            let isSelected = existing != nil
                            let isToday = isCurrentMonth && number == currentDay
                            Button {
                                var updated = selection.wrappedValue
                                if let existing {
                                    updated.remove(existing)
                                } else {
                                    updated.insert(DateComponents(
                                        calendar: calendar, year: shownYear, month: shownMonth, day: number
                                    ))
                                }
                                selection.wrappedValue = updated
                            } label: {
                                Text("\(number)")
                                    .font(.system(size: 13, weight: (isSelected || isToday) ? .semibold : .regular))
                                    .foregroundColor(isSelected ? .white : (isToday ? palette.accent : nil))
                                    .frame(width: 28, height: 28)
                                    .background(
                                        Circle().fill(isSelected ? palette.accent : Color.clear)
                                    )
                                    .frame(width: 30, height: 30)
                            }
                            .buttonStyle(.plain)
                            ._controlHoverHighlight()
                        }
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 258)
    }
}
