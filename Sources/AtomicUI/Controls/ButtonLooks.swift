#if os(macOS) || os(Windows)
@_spi(Host) import AtomicCore
import AtomicRender

extension EnvironmentValues {
    /// Whether the toggle that a button stands for is on, when it stands for one.
    @Entry var _toggledButton: Bool?
    /// Where a control is in its group.
    @Entry var _groupPlace = _GroupPlace()
}

/// Whether a control of a group is at one of its ends.
struct _GroupPlace: Equatable, Sendable {
    var isFirst = true, isLast = true
}

/// Whether a control of a group is a toggle that is on, whose bezel takes the lines at its sides.
struct _IsOnInGroup: LayoutValueKey {
    static let defaultValue = false
}

extension Color {
    /// Black in light views and white in dark ones, as AppKit makes the inks of its controls.
    static func _ink(light: Double, dark: Double) -> Color {
        Color(_light: Color(white: 0, opacity: light), dark: Color(white: 1, opacity: dark))
    }
}

/// The label of a control in a group, or of a menu that also does something by itself, on the part of the bezel it has.
struct _GroupedLabel<Label: View>: _RemoveGlobalActorIsolation, View {
    var isPressed = false
    var isOn = false
    @ViewBuilder let label: () -> Label
    @Environment(\.controlSize) private var controlSize
    @Environment(\._groupPlace) private var place

    var body: some View {
        let metrics = controlSize.pushButtonMetrics
        label()
            .modifier(_LabelHeightLayout(metrics.height - 2 * metrics.verticalPadding))
            .offset(y: controlSize == .mini ? 0 : metrics.labelOffset)
            .padding(.horizontal, controlSize.groupedButtonMetrics.padding)
            .padding(.vertical, metrics.verticalPadding)
            .frame(maxWidth: .infinity, minHeight: metrics.height)
            .opacity(isPressed ? 0.6 : 1.0)
            .background { if isOn { fill } }
    }

    /// The bezel of a button that is on, cut where the control ends. It takes the line that follows it.
    private var fill: some View {
        _NativeControlBezel(RenderControl(.pushButton, size: controlSize.renderSize, isOn: true, isPressed: isPressed))
            .frame(height: controlSize.pushButtonMetrics.height)
            .overlay(alignment: .trailing) {
                if !place.isLast { Color(white: 0, opacity: 0.12).frame(width: 1).offset(x: 1 - Self.overhang) }
            }
            .padding(.leading, place.isFirst ? 0 : -Self.overhang)
            .padding(.trailing, place.isLast ? 0 : -Self.overhang)
            .environment(\.isEnabled, true)
            .clipShape(_PartOfBezel(place: place))
    }

    /// How far the bezel goes on out of sight, for its corners not to show.
    private static var overhang: Double { 20 }
}

/// What a control of a group shows of a bezel: to the line after it, and all of the shadow at the ends of the group.
private struct _PartOfBezel: Shape {
    let place: _GroupPlace

    func path(in rect: LayoutRect) -> Path {
        let start = place.isFirst ? -3.0 : 0, end = place.isLast ? 3.0 : 1
        return Path(LayoutRect(x: Double(rect.minX) + start, y: Double(rect.minY) - 3,
                               width: Double(rect.width) - start + end, height: Double(rect.height) + 6))
    }
}

/// The arrow of the menus of AppKit, two strokes that meet below.
struct _MenuChevron: Shape {
    var half = 2.75, tip = 2.5
    /// Where the strokes start, from the middle of the control.
    var start = -1.5

    func path(in rect: LayoutRect) -> Path {
        var path = Path()
        let x = Double(rect.midX), y = Double(rect.midY) + start
        path.move(to: LayoutPoint(x: x - half, y: y))
        path.addLine(to: LayoutPoint(x: x, y: y + tip))
        path.addLine(to: LayoutPoint(x: x + half, y: y))
        return path
    }
}

/// A button of the bar under a toolbar, as AppKit draws the cells of that bar.
struct _AccessoryBarButton: _RemoveGlobalActorIsolation, View {
    let configuration: ButtonStyleConfiguration
    /// Whether it has a line around, as the ones that do something with the bar itself.
    let hasLine: Bool
    @Environment(\.self) private var environment

    var body: some View {
        let size = environment.controlSize, isLarge = size == .large || size == .extraLarge
        let isOn = environment._toggledButton == true, isPressed = configuration.isPressed
        let metrics: (height: Double, baseline: Double, radius: Double) = switch size {
        case .mini: (14, 10, 4)
        case .small: (16, 12, 5)
        case .regular: (18, 13, 5)
        // Only the ones without a line grow with the large controls.
        case .large, .extraLarge: hasLine ? (18, 13, 5) : (28, 18, 7)
        }
        let shape = RoundedRectangle(cornerRadius: metrics.radius)
        configuration.label
            .multilineTextAlignment(.center)
            .font(.system(size: size.pushButtonMetrics.fontSize))
            .imageScale(isLarge && !hasLine ? .large : .medium)
            // Its symbols have the size of the control, as in a toolbar.
            .environment(\._toolbarSymbolSize, isLarge && !hasLine ? size.pushButtonMetrics.fontSize : nil)
            .modifier(_ControlInk(ink(isOn: isOn, isPressed: isPressed)))
            .modifier(_PushButtonLabelLayout(
                height: metrics.height, padding: CGSize(width: 5, height: 0), baseline: metrics.baseline, tallPadding: 5, tallHeight: 0))
            .background {
                if environment.isEnabled, isOn || isPressed {
                    let amount = isPressed || hasLine ? 0.10 : 0.15
                    shape.fill(Color._ink(light: amount, dark: amount))
                }
                if hasLine {
                    let amount = environment.isEnabled ? 0.3 : 0.15
                    shape.strokeBorder(Color._ink(light: amount, dark: amount), lineWidth: 1)
                }
            }
            .contentShape(Rectangle())
    }

    private func ink(isOn: Bool, isPressed: Bool) -> Color {
        if hasLine { return ._ink(light: 0.85, dark: 0.85) }
        return switch (isOn, isPressed) {
        case (true, true): ._ink(light: 1, dark: 0.9)
        case (true, false): ._ink(light: 0.7, dark: 0.7)
        case (false, true): ._ink(light: 0.55, dark: 0.9)
        case (false, false): ._ink(light: 0.5, dark: 0.55)
        }
    }
}

/// Gives what is in a control its ink, or the one of the disabled ones, unless a color was given to it around.
struct _ControlInk: _RemoveGlobalActorIsolation, ViewModifier {
    let ink: Color
    @Environment(\._hasForegroundStyle) private var hasOwn

    init(_ ink: Color) { self.ink = ink }

    func body(content: Content) -> some View {
        if hasOwn { content } else { content._controlLabel().modifier(_EnabledInk(ink: ink)) }
    }
}

private struct _EnabledInk: _RemoveGlobalActorIsolation, ViewModifier {
    let ink: Color
    @Environment(\.isEnabled) private var isEnabled

    func body(content: Content) -> some View {
        if isEnabled { content.foregroundStyle(ink) } else { content }
    }
}

/// What a button without a bezel shows: secondary text, or in its tint, and in the accent color for a toggle that is on.
struct _BorderlessButton: _RemoveGlobalActorIsolation, View {
    let configuration: ButtonStyleConfiguration
    @Environment(\.self) private var environment

    var body: some View {
        let label = configuration.label._orStandIn().multilineTextAlignment(.center)._standardSpacing(), isPressed = configuration.isPressed
        let isOn = environment._toggledButton
        if environment._hasForegroundStyle {
            label.opacity(isPressed ? 0.6 : 1)
        } else if let tint = environment._tint ?? (isOn == true ? .accentColor : nil) {
            label.foregroundStyle(
                isPressed ? tint.mix(with: environment.colorScheme == .dark ? .white : .black, by: 0.2) : tint)
                .opacity(environment.isEnabled ? 1 : 0.5)
        } else {
            label.modifier(_ControlInk(!isPressed ? ._ink(light: 0.5, dark: 0.55)
                : isOn == nil ? ._ink(light: 0.85, dark: 0.85) : ._ink(light: 0.62, dark: 0.53)))
        }
    }
}

/// Shows only the label, which looks the same when the button is disabled.
struct _BareButtonStyle: _RemoveGlobalActorIsolation, ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        configuration.label.opacity(configuration.isPressed ? 0.8 : 1)
    }
}
#endif
