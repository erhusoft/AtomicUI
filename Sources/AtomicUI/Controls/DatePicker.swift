import Foundation
import AtomicCore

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
public protocol DatePickerStyle: Sendable {
    associatedtype Body: View

    @ViewBuilder func makeBody(configuration: DatePickerStyleConfiguration) -> Self.Body
}

// MARK: - Standard DatePickerStyles

/// The default date picker style (`SwiftUI.DefaultDatePickerStyle`).
public struct DefaultDatePickerStyle: DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components in a compact popover or dropdown (`SwiftUI.CompactDatePickerStyle`).
public struct CompactDatePickerStyle: DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays an interactive calendar and clock widget (`SwiftUI.GraphicalDatePickerStyle`).
public struct GraphicalDatePickerStyle: DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components using scrolling wheels (`SwiftUI.WheelDatePickerStyle`).
public struct WheelDatePickerStyle: DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components as editable text fields (`SwiftUI.FieldDatePickerStyle`).
public struct FieldDatePickerStyle: DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

/// A date picker style that displays components as editable fields with steppers (`SwiftUI.StepperFieldDatePickerStyle`).
public struct StepperFieldDatePickerStyle: DatePickerStyle {
    public init() {}

    public func makeBody(configuration: DatePickerStyleConfiguration) -> AnyView {
        AnyView(EmptyView())
    }
}

extension DatePickerStyle where Self == DefaultDatePickerStyle {
    public static var automatic: DefaultDatePickerStyle { DefaultDatePickerStyle() }
}

extension DatePickerStyle where Self == CompactDatePickerStyle {
    public static var compact: CompactDatePickerStyle { CompactDatePickerStyle() }
}

extension DatePickerStyle where Self == GraphicalDatePickerStyle {
    public static var graphical: GraphicalDatePickerStyle { GraphicalDatePickerStyle() }
}

extension DatePickerStyle where Self == WheelDatePickerStyle {
    public static var wheel: WheelDatePickerStyle { WheelDatePickerStyle() }
}

extension DatePickerStyle where Self == FieldDatePickerStyle {
    public static var field: FieldDatePickerStyle { FieldDatePickerStyle() }
}

extension DatePickerStyle where Self == StepperFieldDatePickerStyle {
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

extension View {
    /// Sets the style for date pickers within this view hierarchy.
    public func datePickerStyle<S: DatePickerStyle>(_ style: S) -> some View {
        environment(\.datePickerStyle, style)
    }
}

// MARK: - _DatePickerStyleLabel

/// A label used within date picker styling (`SwiftUI._DatePickerStyleLabel`).
public struct _DatePickerStyleLabel: View {
    public init() {}

    public var body: AnyView {
        AnyView(EmptyView())
    }
}

// MARK: - DatePicker

/// A control for selecting an absolute date and time (`SwiftUI.DatePicker`).
public struct DatePicker: View {
    public let title: Text
    public let selection: Binding<Date>
    public let displayedComponents: DatePickerComponents

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.title = Text(titleKey)
        self.selection = selection
        self.displayedComponents = displayedComponents
    }

    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Date>,
        displayedComponents: DatePickerComponents = [.date, .hourAndMinute]
    ) {
        self.title = Text(title)
        self.selection = selection
        self.displayedComponents = displayedComponents
    }

    public var body: AnyView {
        AnyView(
            HStack {
                title
                Spacer()
                Text(selection.wrappedValue.description)
            }
        )
    }
}

// MARK: - MultiDatePicker

/// A control for selecting multiple dates in a calendar (`SwiftUI.MultiDatePicker`).
public struct MultiDatePicker: View {
    public let title: Text
    public let selection: Binding<Set<DateComponents>>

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
            VStack {
                title
                Text("\(selection.wrappedValue.count) dates selected")
            }
        )
    }
}
