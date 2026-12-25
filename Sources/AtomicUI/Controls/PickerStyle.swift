@_spi(Host) import AtomicCore

/// Properties of a picker being created (`SwiftUI.PickerStyleConfiguration`).
public struct PickerStyleConfiguration {
    /// A type-erased label for the picker.
    public struct Label: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(_HideableLabel(view))
        }
    }

    /// A type-erased content view for the picker options.
    public struct Content: _RemoveGlobalActorIsolation, View {
        public typealias Body = AnyView
        nonisolated public let body: AnyView

        public init<V: View>(_ view: V) {
            self.body = AnyView(view)
        }
    }

    /// The label of the picker.
    public let label: Label

    /// The options content of the picker.
    public let content: Content

    /// A human-readable description or title of the currently selected value.
    public let selectedTitle: String

    public init(
        label: Label,
        content: Content,
        selectedTitle: String = ""
    ) {
        self.label = label
        self.content = content
        self.selectedTitle = selectedTitle
    }
}

/// A type that applies standard interaction behavior and a custom appearance to all pickers within a view hierarchy (`SwiftUI.PickerStyle`).
public protocol PickerStyle: Sendable {
    /// A view that represents the appearance of a picker.
    associatedtype Body: View = AnyView

    /// Creates a view that represents the body of a picker.
    @ViewBuilder func makeBody(configuration: PickerStyleConfiguration) -> Self.Body
}

extension PickerStyle where Body == AnyView {
    public func makeBody(configuration: PickerStyleConfiguration) -> AnyView {
        AnyView(
            HStack(spacing: 8) {
                configuration.label
                configuration.content
            }
        )
    }
}

/// The default picker style (`SwiftUI.DefaultPickerStyle`).
public struct DefaultPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        MenuPickerStyle().makeBody(configuration: configuration)
    }
}

/// A picker style that presents the options as a menu (`SwiftUI.MenuPickerStyle`).
public struct MenuPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _MenuPicker(configuration: configuration)
        #else
        HStack(spacing: 8) {
            configuration.label
            // The titles come from the options themselves.
            VStack {
                configuration.content
            }
            ._optionMenu()
        }
        #endif
    }
}

/// A picker style that presents options as a horizontal segmented control (`SwiftUI.SegmentedPickerStyle`).
public struct SegmentedPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _SegmentedPicker(configuration: configuration)
        #else
        VStack(alignment: .leading, spacing: 4) {
            configuration.label
            HStack(spacing: 2) {
                configuration.content
            }
            .environment(\._optionAppearance, .segmented)
            .padding(2)
            .background(
                _WithControlPalette { palette in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(palette.track)
                }
            )
        }
        #endif
    }
}

/// A picker style that presents options as a radio button group (`SwiftUI.RadioGroupPickerStyle`).
public struct RadioGroupPickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        _RadioGroup(configuration: configuration)
    }
}

/// A picker style that displays options inline with neighboring content (`SwiftUI.InlinePickerStyle`).
public struct InlinePickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        #if os(macOS) || os(Windows)
        _RadioGroup(configuration: configuration)
        #else
        HStack(spacing: 8) {
            configuration.label
            configuration.content
        }
        #endif
    }
}

/// A picker style that shows the options side by side inside a menu, and as a segmented control outside
/// (`SwiftUI.PalettePickerStyle`).
public struct PalettePickerStyle: PickerStyle {
    public init() {}

    public func makeBody(configuration: PickerStyleConfiguration) -> some View {
        SegmentedPickerStyle().makeBody(configuration: configuration)
    }
}

extension PickerStyle where Self == PalettePickerStyle {
    public static var palette: PalettePickerStyle { PalettePickerStyle() }
}

extension PickerStyle where Self == DefaultPickerStyle {
    public static var automatic: DefaultPickerStyle { DefaultPickerStyle() }
}

extension PickerStyle where Self == MenuPickerStyle {
    public static var menu: MenuPickerStyle { MenuPickerStyle() }
}

extension PickerStyle where Self == SegmentedPickerStyle {
    public static var segmented: SegmentedPickerStyle { SegmentedPickerStyle() }
}

extension PickerStyle where Self == RadioGroupPickerStyle {
    public static var radioGroup: RadioGroupPickerStyle { RadioGroupPickerStyle() }
}

extension PickerStyle where Self == InlinePickerStyle {
    public static var inline: InlinePickerStyle { InlinePickerStyle() }
}

struct PickerStyleKey: EnvironmentKey {
    static let defaultValue: any PickerStyle = DefaultPickerStyle()
}

extension EnvironmentValues {
    public var pickerStyle: any PickerStyle {
        get { self[PickerStyleKey.self] }
        set { self[PickerStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Sets the style for pickers within this view hierarchy.
    public func pickerStyle<S: PickerStyle>(_ style: S) -> some View {
        environment(\.pickerStyle, style)
    }
}

/// The choices of a radio group, one under another unless `horizontalRadioGroupLayout()` puts them side by side.
struct _RadioGroup: _RemoveGlobalActorIsolation, View {
    let configuration: PickerStyleConfiguration
    @Environment(\._isRadioGroupHorizontal) private var isHorizontal
    @Environment(\._formLayout) private var form

    var body: some View {
        // A grouped form has one line for each control.
        let layout = isHorizontal || form == .grouped ? AnyLayout(HStackLayout(spacing: form == .grouped ? 16 : 10))
            : AnyLayout(VStackLayout(alignment: .leading, spacing: 4))
        _LabeledControl(configuration.label, alignment: .firstTextBaseline, fillsRows: false) {
            layout { configuration.content._controlLabel().environment(\._optionAppearance, .radio) }
                ._accessibilityContainer(.radioGroup)
        }
    }
}

#if os(macOS) || os(Windows)
/// A picker with its choices side by side in one control.
private struct _SegmentedPicker: _RemoveGlobalActorIsolation, View {
    let configuration: PickerStyleConfiguration
    @Environment(\.controlSize) private var controlSize

    var body: some View {
        _LabeledControl(configuration.label._bodyLabel()) {
            // A segment has the title of a label; a toolbar, its icon.
            configuration.content
                .transformEnvironment(\.self) { values in
                    if !values._isInToolbar, values.labelStyle is DefaultLabelStyle { values.labelStyle = TitleOnlyLabelStyle() }
                }
                ._segmentedChrome()
                ._controlBaseline(_ControlBaseline.segmented[controlSize])
        }
    }
}

/// A picker that opens a menu: a pop up button, or the value with a small box in a grouped form.
struct _MenuPicker: _RemoveGlobalActorIsolation, View {
    let configuration: PickerStyleConfiguration
    @Environment(\._formLayout) private var form
    @Environment(\.controlSize) private var controlSize
    @Environment(\.labelsHidden) private var labelsHidden

    var body: some View {
        _LabeledControl(configuration.label._bodyLabel()) {
            // The titles come from the options themselves; the pop up button takes the width that is left.
            if form == .grouped {
                configuration.content
                    ._optionMenu(isPlain: true)
                    .fixedSize()
                    .padding(.leading, labelsHidden ? 10 : 0)
                    // Alone it is as high as the button; beside its label only the largest makes the row higher.
                    .frame(minHeight: labelsHidden ? controlSize.popupMetrics.height
                        : controlSize.popupMetrics.height > 20 ? 22 : nil)
                    .overlay(alignment: .trailing) {
                        _MenuArrow(symbol: "chevron.up.chevron.down").allowsHitTesting(false)
                    }
            } else {
                configuration.content
                    ._optionMenu()
                    ._controlBaseline(_ControlBaseline.menu[controlSize])
            }
        }
    }
}
#endif
