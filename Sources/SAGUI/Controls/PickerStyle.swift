import SAGCore

/// A type that applies standard interaction behavior and a custom appearance to all pickers within a view hierarchy (`SwiftUI.PickerStyle`).
public protocol PickerStyle: Sendable {
}

/// The default picker style (`SwiftUI.DefaultPickerStyle`).
public struct DefaultPickerStyle: PickerStyle {
    public init() {}
}

/// A picker style that presents the options as a menu (`SwiftUI.MenuPickerStyle`).
public struct MenuPickerStyle: PickerStyle {
    public init() {}
}

/// A picker style that presents options as a horizontal segmented control (`SwiftUI.SegmentedPickerStyle`).
public struct SegmentedPickerStyle: PickerStyle {
    public init() {}
}

/// A picker style that presents options as a radio button group (`SwiftUI.RadioGroupPickerStyle`).
public struct RadioGroupPickerStyle: PickerStyle {
    public init() {}
}

/// A picker style that displays options inline with neighboring content (`SwiftUI.InlinePickerStyle`).
public struct InlinePickerStyle: PickerStyle {
    public init() {}
}

struct PickerStyleKey: EnvironmentKey {
    static let defaultValue: any PickerStyle = DefaultPickerStyle()
}

extension EnvironmentValues {
    var pickerStyle: any PickerStyle {
        get { self[PickerStyleKey.self] }
        set { self[PickerStyleKey.self] = newValue }
    }
}

extension View {
    /// Sets the style for pickers within this view hierarchy.
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View {
        environment(\.pickerStyle, style)
    }
}
