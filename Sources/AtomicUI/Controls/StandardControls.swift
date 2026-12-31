import Foundation
@_spi(Host) import AtomicCore
import AtomicKit
import AtomicRender

// MARK: - ColorPicker

/// A control used to select a color (`SwiftUI.ColorPicker`).
public struct ColorPicker<Label: View>: _RemoveGlobalActorIsolation, View {
    public let titleKey: LocalizedStringKey?
    public let label: Label
    public let selection: Binding<Color>
    public let supportsOpacity: Bool

    public init(
        _ titleKey: LocalizedStringKey,
        selection: Binding<Color>,
        supportsOpacity: Bool = true
    ) where Label == Text {
        self.titleKey = titleKey
        self.label = Text(titleKey)
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S,
        selection: Binding<Color>,
        supportsOpacity: Bool = true
    ) where Label == Text {
        self.titleKey = nil
        self.label = Text(title)
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    public init(
        selection: Binding<Color>,
        supportsOpacity: Bool = true,
        @ViewBuilder label: () -> Label
    ) {
        self.titleKey = nil
        self.label = label()
        self.selection = selection
        self.supportsOpacity = supportsOpacity
    }

    #if canImport(CoreGraphics)
    /// A color that a program keeps as the system's (`SwiftUI.ColorPicker.init(selection:supportsOpacity:label:)`).
    public init(selection: Binding<CoreGraphics.CGColor>, supportsOpacity: Bool = true, @ViewBuilder label: () -> Label) {
        self.init(selection: Binding(get: { Color(cgColor: selection.wrappedValue) },
                                     set: { selection.wrappedValue = $0.resolve(in: EnvironmentValues()).cgColor }),
                  supportsOpacity: supportsOpacity, label: label)
    }

    public init(_ titleKey: LocalizedStringKey, selection: Binding<CoreGraphics.CGColor>, supportsOpacity: Bool = true)
    where Label == Text {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, selection: Binding<CoreGraphics.CGColor>, supportsOpacity: Bool = true)
    where Label == Text {
        self.init(selection: selection, supportsOpacity: supportsOpacity) { Text(title) }
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<CoreGraphics.CGColor>,
        supportsOpacity: Bool = true
    ) where Label == Text {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, supportsOpacity: supportsOpacity)
    }
    #endif

    @Environment(\._formLayout) private var form
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.controlSize) private var controlSize
    @State private var showsPanel = false

    @Environment(\._isInMenu) private var isInMenu

    public var body: AnyView {
        if isInMenu { return AnyView(label._menuText()) }
        let well = controlSize.colorWellSize
        let selection = selection
        let supportsOpacity = supportsOpacity
        let showsPanel = $showsPanel
        let chosen = selection.wrappedValue
        return AnyView(
            _LabeledControl(label._bodyLabel()) {
                Button {
                    showsPanel.wrappedValue = true
                } label: {
                    _ColorSwatch(color: chosen)
                        .padding(controlSize == .mini || controlSize == .small ? 2 : 3)
                        .frame(width: well.width, height: well.height)
                        // A disabled one looks the same, so that its color is seen.
                        .background(_NativeControlBezel(RenderControl(.pushButton, size: controlSize.renderSize)).environment(\.isEnabled, true))
                        .compositingGroup()
                }
                .buttonStyle(_BareButtonStyle())
                ._controlBaseline(_ControlBaseline.colorWell[controlSize])
                ._anchoredPopover(isPresented: showsPanel) {
                    _ColorPickerPanel(selection: selection, supportsOpacity: supportsOpacity)
                }
                ._accessibility(.colorWell) {
                    let color = chosen.resolve(in: EnvironmentValues())
                    $0.value = "rgb \(color.red) \(color.green) \(color.blue) \(color.opacity)"
                }
            }
            ._standardSpacing()
        )
    }
}

extension ControlSize {
    /// The size of the button of a color picker, as on the Mac.
    fileprivate var colorWellSize: (width: Double, height: Double) {
        switch self {
        case .mini: (29, 15)
        case .small: (33, 17)
        case .regular: (44, 23)
        case .large, .extraLarge: (55, 29)
        }
    }
}

/// The color that a color well shows.
private struct _ColorSwatch: _RemoveGlobalActorIsolation, View {
    let color: Color
    @Environment(\.colorScheme) private var colorScheme

    /// The half below the line that goes up from the bottom left.
    private struct LowerHalf: Shape {
        func path(in rect: LayoutRect) -> Path {
            Path { path in
                path.move(to: LayoutPoint(x: rect.minX, y: rect.maxY))
                path.addLine(to: LayoutPoint(x: rect.maxX, y: rect.minY))
                path.addLine(to: LayoutPoint(x: rect.maxX, y: rect.maxY))
                path.closeSubpath()
            }
        }
    }

    var body: some View {
        let dark = colorScheme == .dark
        let rim = Color(white: dark ? 1 : 0, opacity: 0.2)
        ZStack {
            // What is seen through a color is black above and white below.
            if color.opacity < 1 {
                Color(white: 0)
                LowerHalf().fill(Color(white: 1))
            }
            color
            if color._changesWithAppearance {
                // A line inside its edge leaves another of the color above and below.
                Rectangle().strokeBorder(rim, lineWidth: 1)
                let line = Color(white: 1.0 / 3), side = Color(white: dark ? 0.467 : 0.267)
                VStack(spacing: 0) {
                    line.frame(height: 1)
                    HStack(spacing: 0) { side.frame(width: 1); Spacer(minLength: 0); side.frame(width: 1) }
                    line.frame(height: 1)
                }
                .padding(.vertical, 1)
            } else {
                RoundedRectangle(cornerRadius: 2).strokeBorder(rim, lineWidth: 1)
            }
        }
        .clipShape(RoundedRectangle(cornerRadius: 2))
    }
}

/// The colors of the palette in a color picker.
private let colorPickerPalette: [Color] = [
    Color(red: 1, green: 0.23, blue: 0.19), Color(red: 1, green: 0.58, blue: 0),
    Color(red: 1, green: 0.8, blue: 0), Color(red: 0.2, green: 0.78, blue: 0.35),
    Color(red: 0, green: 0.48, blue: 1), Color(red: 0.69, green: 0.32, blue: 0.87),
    Color(red: 1, green: 0.18, blue: 0.33), Color(red: 0.64, green: 0.52, blue: 0.37),
    Color(red: 0, green: 0, blue: 0), Color(red: 0.56, green: 0.56, blue: 0.58),
    Color(red: 1, green: 1, blue: 1), Color(red: 0.35, green: 0.78, blue: 0.98),
]

/// Apple-style SwiftUI `Colors` popover with Grid, Spectrum, Sliders, Opacity, Eyedropper, and saved swatches.
struct _ColorPickerPanel: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Color>
    let supportsOpacity: Bool
    @State private var mode = 2 // 0: Grid, 1: Spectrum, 2: Sliders
    @State private var customSwatches: [Color] = []
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        let selection = selection
        let supportsOpacity = supportsOpacity
        let chosen = selection.wrappedValue
        let dark = colorScheme == .dark
        let secondary = Color(white: dark ? 1 : 0, opacity: dark ? 0.58 : 0.52)
        let badgeBg = Color(white: dark ? 1 : 0, opacity: dark ? 0.10 : 0.08)

        func hexString(_ c: Color) -> String {
            let r = Int((min(1, max(0, c.red)) * 255).rounded())
            let g = Int((min(1, max(0, c.green)) * 255).rounded())
            let b = Int((min(1, max(0, c.blue)) * 255).rounded())
            return String(format: "#%02X%02X%02X", r, g, b)
        }

        func component(_ title: String, _ path: WritableKeyPath<Color, Double>, showByte: Bool = true) -> some View {
            let val = selection.wrappedValue[keyPath: path]
            return HStack(spacing: 8) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(secondary)
                    .frame(width: 48, alignment: .leading)
                Slider(value: Binding(
                    get: { selection.wrappedValue[keyPath: path] },
                    set: { value in
                        var color = selection.wrappedValue
                        color[keyPath: path] = min(1, max(0, value))
                        selection.wrappedValue = color
                    }))
                Text(showByte ? "\(Int((val * 255).rounded()))" : "\(Int((val * 100).rounded()))%")
                    .font(.system(size: 11, weight: .medium, design: .monospaced))
                    .frame(width: 38, height: 20)
                    .background(RoundedRectangle(cornerRadius: 5).fill(badgeBg))
            }
        }

        let allSwatches = colorPickerPalette + customSwatches

        return VStack(alignment: .leading, spacing: 10) {
            // Header: Eyedropper + "Colors"
            HStack {
                Button {
                    let allowOpacity = supportsOpacity
                    nonisolated(unsafe) let target = selection
                    MainActor.assumeIsolated {
                        let sampler = NSColorSampler()
                        sampler.show { sampled in
                            guard let rgb = sampled else { return }
                            target.wrappedValue = Color(
                                red: rgb.redComponent,
                                green: rgb.greenComponent,
                                blue: rgb.blueComponent,
                                opacity: allowOpacity ? rgb.alphaComponent : 1.0
                            )
                        }
                    }
                } label: {
                    Image(systemName: "eyedropper")
                        .font(.system(size: 13))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                Spacer()
                Text("Colors")
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                Button {
                    let initialColor = selection.wrappedValue
                    let allowOpacity = supportsOpacity
                    nonisolated(unsafe) let target = selection
                    MainActor.assumeIsolated {
                        NSColorPanel.shared.present(
                            initial: NSColor(
                                srgbRed: initialColor.red,
                                green: initialColor.green,
                                blue: initialColor.blue,
                                alpha: initialColor.opacity
                            ),
                            supportsOpacity: allowOpacity
                        ) { updated in
                            target.wrappedValue = Color(
                                red: updated.redComponent,
                                green: updated.greenComponent,
                                blue: updated.blueComponent,
                                opacity: allowOpacity ? updated.alphaComponent : 1.0
                            )
                        }
                    }
                } label: {
                    Image(systemName: "paintpalette")
                        .font(.system(size: 13))
                        .foregroundColor(.accentColor)
                }
                .buttonStyle(.plain)
                .help("Show Colors Panel…")
            }

            // Segmented Mode Picker: Grid | Spectrum | Sliders
            Picker("Mode", selection: $mode) {
                Text("Grid").tag(0)
                Text("Spectrum").tag(1)
                Text("Sliders").tag(2)
            }
            .pickerStyle(.segmented)
            .labelsHidden()

            // Active Mode Content
            if mode == 0 {
                _ColorGridPickerView(selection: selection, supportsOpacity: supportsOpacity)
            } else if mode == 1 {
                _ColorSpectrumPickerView(selection: selection, supportsOpacity: supportsOpacity)
            } else {
                VStack(alignment: .leading, spacing: 8) {
                    component("Red", \.red)
                    component("Green", \.green)
                    component("Blue", \.blue)
                    HStack {
                        Text("Display P3 Hex")
                            .font(.system(size: 11))
                            .foregroundColor(secondary)
                        Spacer()
                        Text(hexString(chosen))
                            .font(.system(size: 11, weight: .medium, design: .monospaced))
                            .padding(.horizontal, 8)
                            .padding(.vertical, 3)
                            .background(RoundedRectangle(cornerRadius: 5).fill(badgeBg))
                    }
                }
            }

            if supportsOpacity {
                Divider()
                component("Opacity", \.opacity, showByte: false)
            }

            Divider()

            // Bottom Tray: Large selected swatch + favorite color circles + '+' button
            HStack(alignment: .top, spacing: 10) {
                RoundedRectangle(cornerRadius: 8)
                    .fill(chosen)
                    .frame(width: 44, height: 44)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color(white: dark ? 1 : 0, opacity: 0.18), lineWidth: 1)
                    )

                LazyVGrid(columns: Array(repeating: GridItem(.fixed(20), spacing: 6), count: 6), spacing: 6) {
                    ForEach(Array(allSwatches.enumerated()), id: \.offset) { _, color in
                        Button {
                            var picked = color
                            if supportsOpacity { picked.opacity = selection.wrappedValue.opacity }
                            selection.wrappedValue = picked
                        } label: {
                            Circle()
                                .fill(color)
                                .frame(width: 18, height: 18)
                                .overlay(
                                    Circle().stroke(Color(white: dark ? 1 : 0, opacity: 0.15), lineWidth: 0.75)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                    if customSwatches.count < 6 {
                        Button {
                            customSwatches.append(chosen)
                        } label: {
                            ZStack {
                                Circle().fill(badgeBg).frame(width: 18, height: 18)
                                Image(systemName: "plus")
                                    .font(.system(size: 10, weight: .semibold))
                            }
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(12)
        .frame(width: 268)
    }
}

/// 10×5 Apple-style color grid (grayscale row + 4 hue/brightness bands).
private struct _ColorGridPickerView: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Color>
    let supportsOpacity: Bool

    private static let rows: [[Color]] = {
        var result: [[Color]] = []
        // Row 0: grayscale from white to black
        result.append((0..<10).map { i in
            let w = 1.0 - Double(i) / 9.0
            return Color(red: w, green: w, blue: w)
        })
        // Rows 1..4: hue spectrum at varying saturation & brightness
        let bands: [(Double, Double)] = [(0.45, 1.0), (0.85, 1.0), (1.0, 0.85), (1.0, 0.55)]
        for (sat, bri) in bands {
            result.append((0..<10).map { i in
                _hsbColor(hue: Double(i) / 10.0, saturation: sat, brightness: bri)
            })
        }
        return result
    }()

    var body: some View {
        let selection = selection
        let supportsOpacity = supportsOpacity
        VStack(spacing: 2) {
            ForEach(Array(Self.rows.enumerated()), id: \.offset) { _, row in
                HStack(spacing: 2) {
                    ForEach(Array(row.enumerated()), id: \.offset) { _, color in
                        Button {
                            var picked = color
                            if supportsOpacity { picked.opacity = selection.wrappedValue.opacity }
                            selection.wrappedValue = picked
                        } label: {
                            Rectangle()
                                .fill(color)
                                .frame(width: 22, height: 22)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .cornerRadius(6)
    }
}

/// Interactive 2D smooth Saturation×Brightness gradient + Rainbow Hue slider matching modern macOS/SwiftUI pickers.
private struct _ColorSpectrumPickerView: _RemoveGlobalActorIsolation, View {
    let selection: Binding<Color>
    let supportsOpacity: Bool
    @State private var rememberedHue: Double?

    var body: some View {
        let selection = selection
        let supportsOpacity = supportsOpacity
        let rememberedHue = $rememberedHue
        let chosen = selection.wrappedValue
        let hsb = _rgbToHSB(chosen)
        let hue = hsb.s > 0.001 ? hsb.h : (rememberedHue.wrappedValue ?? hsb.h)
        let sat = hsb.s
        let bri = hsb.b
        let pureHue = _hsbColor(hue: hue, saturation: 1, brightness: 1)
        let width = 244.0
        let height = 132.0
        let barHeight = 14.0

        func apply(h: Double, s: Double, b: Double) {
            rememberedHue.wrappedValue = h
            var c = _hsbColor(hue: h, saturation: s, brightness: b)
            if supportsOpacity { c.opacity = selection.wrappedValue.opacity }
            selection.wrappedValue = c
        }

        return VStack(spacing: 10) {
            // Smooth 2D Saturation (horizontal) × Brightness (vertical) pad
            ZStack(alignment: .topLeading) {
                LinearGradient(
                    colors: [Color.white, pureHue],
                    startPoint: .leading,
                    endPoint: .trailing
                )
                LinearGradient(
                    colors: [Color.black.opacity(0), Color.black],
                    startPoint: .top,
                    endPoint: .bottom
                )
                Circle()
                    .fill(Color(red: chosen.red, green: chosen.green, blue: chosen.blue))
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2.2))
                    .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 0.75))
                    .offset(
                        x: min(width - 7, max(7, sat * width)) - 7,
                        y: min(height - 7, max(7, (1.0 - bri) * height)) - 7
                    )
            }
            .frame(width: width, height: height)
            .cornerRadius(8)
            ._onPointerDrag { pt, size in
                let w = max(1, size.width)
                let h = max(1, size.height)
                let nextSat = min(1, max(0, pt.x / w))
                let nextBri = min(1, max(0, 1.0 - pt.y / h))
                apply(h: hue, s: nextSat, b: nextBri)
            }

            // Smooth Rainbow Hue Bar
            ZStack(alignment: .leading) {
                Capsule()
                    .fill(LinearGradient(
                        colors: [
                            Color(red: 1, green: 0, blue: 0),
                            Color(red: 1, green: 1, blue: 0),
                            Color(red: 0, green: 1, blue: 0),
                            Color(red: 0, green: 1, blue: 1),
                            Color(red: 0, green: 0, blue: 1),
                            Color(red: 1, green: 0, blue: 1),
                            Color(red: 1, green: 0, blue: 0),
                        ],
                        startPoint: .leading,
                        endPoint: .trailing
                    ))
                    .frame(width: width, height: barHeight)
                Circle()
                    .fill(pureHue)
                    .frame(width: 14, height: 14)
                    .overlay(Circle().stroke(Color.white, lineWidth: 2.2))
                    .overlay(Circle().stroke(Color.black.opacity(0.35), lineWidth: 0.75))
                    .offset(x: min(width - 14, max(0, hue * (width - 14))), y: 0)
            }
            .frame(width: width, height: barHeight)
            ._onPointerDrag { pt, size in
                let w = max(1, size.width)
                let nextHue = min(0.9999, max(0, pt.x / w))
                apply(h: nextHue, s: max(sat, 0.01), b: max(bri, 0.05))
            }
        }
    }
}

private func _rgbToHSB(_ c: Color) -> (h: Double, s: Double, b: Double) {
    let r = min(1, max(0, c.red))
    let g = min(1, max(0, c.green))
    let b = min(1, max(0, c.blue))
    let maxVal = max(r, g, b)
    let minVal = min(r, g, b)
    let delta = maxVal - minVal
    let brightness = maxVal
    let saturation = maxVal > 0 ? (delta / maxVal) : 0
    var hue = 0.0
    if delta > 0.0001 {
        if maxVal == r {
            hue = ((g - b) / delta).truncatingRemainder(dividingBy: 6)
        } else if maxVal == g {
            hue = ((b - r) / delta) + 2
        } else {
            hue = ((r - g) / delta) + 4
        }
        hue /= 6.0
        if hue < 0 { hue += 1.0 }
    }
    return (hue, saturation, brightness)
}

private func _hsbColor(hue: Double, saturation: Double, brightness: Double) -> Color {
    let h = ((hue.truncatingRemainder(dividingBy: 1.0)) + 1.0).truncatingRemainder(dividingBy: 1.0) * 6.0
    let sector = Int(h)
    let f = h - Double(sector)
    let p = brightness * (1.0 - saturation)
    let q = brightness * (1.0 - saturation * f)
    let t = brightness * (1.0 - saturation * (1.0 - f))
    let (r, g, b): (Double, Double, Double) = switch sector % 6 {
    case 0: (brightness, t, p)
    case 1: (q, brightness, p)
    case 2: (p, brightness, t)
    case 3: (p, q, brightness)
    case 4: (t, p, brightness)
    default: (brightness, p, q)
    }
    return Color(red: r, green: g, blue: b)
}

// MARK: - ControlGroup Styles & Protocol

/// A control group style that presents controls in a compact popup menu (`SwiftUI.CompactMenuControlGroupStyle`).
public struct CompactMenuControlGroupStyle: _RemoveGlobalActorIsolation, ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        HStack(spacing: 4) {
            configuration.content
        }
        .controlSize(.small)
    }
}

/// A control group style that presents controls in a menu (`SwiftUI.MenuControlGroupStyle`).
public struct MenuControlGroupStyle: _RemoveGlobalActorIsolation, ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        HStack(spacing: 6) {
            configuration.content
        }
    }
}

/// A control group style for navigation controls (`SwiftUI.NavigationControlGroupStyle`).
public struct NavigationControlGroupStyle: _RemoveGlobalActorIsolation, ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        _NavigationControlGroup(content: configuration.content)
    }
}

private struct _NavigationControlGroup<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: Content
    @Environment(\._isInToolbar) private var isInToolbar

    var body: some View {
        if isInToolbar {
            HStack(spacing: 2) { content }.environment(\._isInNavigationGroup, true)
        } else {
            HStack(spacing: 2) { content }.buttonStyle(.borderless)
        }
    }
}

extension EnvironmentValues {
    /// Whether it is in a group of a toolbar that goes back and forward, whose buttons are broader.
    @Entry var _isInNavigationGroup = false
}

/// A control group style that formats controls into a palette (`SwiftUI.PaletteControlGroupStyle`).
public struct PaletteControlGroupStyle: _RemoveGlobalActorIsolation, ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        HStack(spacing: 6) {
            configuration.content
        }
        .padding(.horizontal, 6)
        .padding(.vertical, 4)
        .background(_WithControlPalette { RoundedRectangle(cornerRadius: 6).fill($0.subtle) })
    }
}

nonisolated extension ControlGroupStyle where Self == CompactMenuControlGroupStyle {
    public static var compactMenu: CompactMenuControlGroupStyle { CompactMenuControlGroupStyle() }
}

nonisolated extension ControlGroupStyle where Self == MenuControlGroupStyle {
    public static var menu: MenuControlGroupStyle { MenuControlGroupStyle() }
}

nonisolated extension ControlGroupStyle where Self == NavigationControlGroupStyle {
    public static var navigation: NavigationControlGroupStyle { NavigationControlGroupStyle() }
}

nonisolated extension ControlGroupStyle where Self == PaletteControlGroupStyle {
    public static var palette: PaletteControlGroupStyle { PaletteControlGroupStyle() }
}

// MARK: - LabeledControlGroupContent

/// Content wrapper for labeled control groups (`SwiftUI.LabeledControlGroupContent`).
public struct LabeledControlGroupContent<Content: View, Label: View>: _RemoveGlobalActorIsolation, View {
    public let content: Content
    /// What names the group where it turns into a menu; it does not show beside the controls.
    public let label: Label

    public init(content: Content, label: Label) {
        self.content = content
        self.label = label
    }

    public var body: some View { content }
}

private protocol _LabeledGroupContent {
    var controls: AnyView { get }
    var name: AnyView { get }
}
extension LabeledControlGroupContent: _LabeledGroupContent {
    fileprivate var controls: AnyView { AnyView(content) }
    fileprivate var name: AnyView { AnyView(label) }
}

// MARK: - ControlGroup

/// A container that presents related controls together (`SwiftUI.ControlGroup`).
public struct ControlGroup<Content: View>: _RemoveGlobalActorIsolation, View {
    public let content: Content
    @Environment(\.controlSize) private var controlSize
    @Environment(\.controlGroupStyle) private var style
    @Environment(\._isInMenu) private var isInMenu
    @Environment(\._isInToolbar) private var isInToolbar
    /// The style that draws the group it was made from, if a style made it.
    private var styleInUse: Any.Type?

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// The group a style is given, to draw it with something around (`SwiftUI.ControlGroup.init(_:)`).
    public init(_ configuration: ControlGroupStyleConfiguration) where Content == ControlGroupStyleConfiguration.Content {
        self.content = configuration.content
        self.styleInUse = configuration.styleInUse
    }

    /// A group with a label, which only shows where the group turns into a menu (`SwiftUI.ControlGroup.init(content:label:)`).
    public init<C: View, L: View>(@ViewBuilder content: () -> C, @ViewBuilder label: () -> L)
    where Content == LabeledControlGroupContent<C, L> {
        self.content = LabeledControlGroupContent(content: content(), label: label())
    }

    public init<C: View>(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Text> {
        self.init(content: content) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<C: View, S: StringProtocol>(_ title: S, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Text> {
        self.init(content: content) { Text(title) }
    }

    public init<C: View>(_ titleKey: LocalizedStringKey, systemImage: String, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Label<Text, Image>> {
        self.init(content: content) { Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    public init<C: View, S: StringProtocol>(_ title: S, systemImage: String, @ViewBuilder content: () -> C)
    where Content == LabeledControlGroupContent<C, Label<Text, Image>> {
        self.init(content: content) { Label(title, systemImage: systemImage) }
    }

    public var body: AnyView {
        if isInMenu {
            let labeled = content as? any _LabeledGroupContent
            let isPalette = style is PaletteControlGroupStyle
            let controls = labeled?.controls ?? AnyView(content)
            return AnyView(_Submenu(.init(isPalette: isPalette), isNamedByItems: style is AutomaticControlGroupStyle) {
                if isPalette { controls.labelStyle(.titleAndIcon) } else { controls }
            } label: {
                labeled?.name ?? AnyView(EmptyView())
            })
        }
        if !(style is AutomaticControlGroupStyle), styleInUse != type(of: style) {
            let labeled = content as? any _LabeledGroupContent
            var configuration = ControlGroupStyleConfiguration(content: .init(content), label: .init(labeled?.name ?? AnyView(EmptyView())))
            configuration.styleInUse = type(of: style)
            func open<S: ControlGroupStyle>(_ style: S) -> AnyView { AnyView(style.makeBody(configuration: configuration)) }
            return _openExistential(style, do: open)
        }
        // In a toolbar each one is a button by itself.
        if isInToolbar { return AnyView(HStack(spacing: 8) { (content as? any _LabeledGroupContent)?.controls ?? AnyView(content) }) }
        let size = controlSize
        return AnyView(
            Group(subviews: (content as? any _LabeledGroupContent)?.controls ?? AnyView(content)) { subviews in
                // With nothing in it there is no bezel: it takes its place, with no height [O: AtomicUI/Probes, `empties`].
                if subviews.isEmpty { Color.clear.frame(width: 0, height: 0) } else {
                _SegmentsLayout {
                    _NativeControlBezel(.plainBezel(size: size.renderSize))
                        .frame(height: size.popupMetrics.height)
                        .padding(.horizontal, size.groupedButtonMetrics.bezelInset)
                        .offset(y: size.groupedButtonMetrics.bezelOffset)
                        // Only the labels tell a disabled one.
                        .environment(\.isEnabled, true)
                    ForEach(subviews.indices, id: \.self) { index in
                        if index > 0 { _SegmentLine(isDark: true, height: size.groupedButtonMetrics.lineHeight) }
                        subviews[index].environment(\._groupPlace, _GroupPlace(isFirst: index == 0, isLast: index == subviews.count - 1))
                    }
                }
                .environment(\._inControlGroup, true)
                .frame(height: size.popupMetrics.height)
                .compositingGroup()
                }
            }
            ._accessibilityContainer(.group)
        )
    }
}

extension RenderControl {
    /// The bezel of a control made of several pieces.
    static func plainBezel(size: RenderControl.Size, isPressed: Bool = false) -> RenderControl {
        var control = RenderControl(.pullDownButton, size: size, isPressed: isPressed)
        control.showsIndicator = false
        return control
    }
}

/// Puts the pieces of a control beside each other on its bezel, which comes first, with a line between every two. What
/// the control has to spare is shared by the pieces in equal parts of whole points [O].
private struct _SegmentsLayout: Layout {
    private func widths(in width: Double?, _ subviews: LayoutSubviews) -> [Double] {
        var widths = subviews.dropFirst().map { Double($0.sizeThatFits(.unspecified).width.rounded(.up)) }
        guard let width, width.isFinite, !widths.isEmpty else { return widths }
        let count = (widths.count + 1) / 2
        let part = ((width - widths.reduce(0, +)) / Double(count)).rounded(.down)
        for index in stride(from: 0, to: widths.count, by: 2) { widths[index] = max(0, widths[index] + part) }
        return widths
    }

    func sizeThatFits(proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) -> LayoutSize {
        let height = subviews.dropFirst().map { $0.sizeThatFits(.unspecified).height }.max() ?? 0
        let width = proposal.width.map { Double($0) }.flatMap { $0.isFinite ? $0 : nil } ?? widths(in: nil, subviews).reduce(0, +)
        return LayoutSize(width: width, height: proposal.height.map { Double($0) } ?? Double(height))
    }

    func placeSubviews(in bounds: LayoutRect, proposal: ProposedLayoutSize, subviews: LayoutSubviews, cache: inout Void) {
        let widths = widths(in: Double(bounds.width), subviews)
        subviews.first?.place(at: LayoutPoint(x: bounds.minX, y: bounds.minY),
                              proposal: ProposedLayoutSize(width: widths.reduce(0, +), height: bounds.height))
        var x = Double(bounds.minX)
        let isOn = subviews.dropFirst().map { $0[_IsOnInGroup.self] }
        for (index, (view, width)) in zip(subviews.dropFirst(), widths).enumerated() {
            // No line shows beside a control that is on.
            let isHidden = index % 2 == 1 && (isOn[index - 1] || index + 1 < isOn.count && isOn[index + 1])
            view.place(at: LayoutPoint(x: x, y: bounds.midY), anchor: .leading,
                       proposal: ProposedLayoutSize(width: isHidden ? 0 : width, height: bounds.height))
            x += width
        }
    }
}

/// The line between two pieces of a control that share a border.
struct _SegmentLine: _RemoveGlobalActorIsolation, View {
    /// Whether it is dark in the dark as well, as the ones between buttons are.
    var isDark = false
    var height = 13.0
    @Environment(\.colorScheme) private var colorScheme

    var body: some View {
        Rectangle().fill(isDark ? Color(white: 0, opacity: colorScheme == .dark ? 0.16 : 0.10)
            : Color(white: colorScheme == .dark ? 1 : 0, opacity: 0.12)).frame(height: height).frame(maxWidth: 1)
    }
}

// MARK: - DisclosureGroup

/// A view that shows or hides another content view (`SwiftUI.DisclosureGroup`).
public struct DisclosureGroup<Label: View, Content: View>: _RemoveGlobalActorIsolation, View {
    public let label: Label
    public let content: Content
    private let external: Binding<Bool>?
    /// Whether it is open, when nobody outside keeps it.
    @State private var ownExpansion = false

    public var isExpanded: Binding<Bool> { external ?? $ownExpansion }

    private init(external: Binding<Bool>?, label: Label, content: Content) {
        self.external = external
        self.label = label
        self.content = content
    }

    public init(
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.init(external: isExpanded, label: label(), content: content())
    }

    public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.init(external: nil, label: label(), content: content())
    }

    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(external: nil, label: Text(titleKey), content: content())
    }

    public init(
        _ titleKey: LocalizedStringKey,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(external: isExpanded, label: Text(titleKey), content: content())
    }

    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) where Label == Text {
        self.init(external: nil, label: Text(title), content: content())
    }

    public init<S: StringProtocol>(
        _ title: S,
        isExpanded: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(external: isExpanded, label: Text(title), content: content())
    }

    @Environment(\.disclosureGroupStyle) private var style

    public var body: AnyView {
        let configuration = DisclosureGroupStyleConfiguration(isExpanded: isExpanded, content: .init(content), label: .init(label))
        func open<S: DisclosureGroupStyle>(_ style: S) -> AnyView { AnyView(style.makeBody(configuration: configuration)) }
        return open(style)
    }
}

extension DisclosureGroup: _ListDisclosure {
    var _listParts: (isExpanded: Binding<Bool>?, label: Any, content: Any) { (external, label, content) }
}

// MARK: - ContentUnavailableView

/// An interface element that indicates content is missing or unavailable (`SwiftUI.ContentUnavailableView`).
public struct ContentUnavailableView<Label: View, Description: View, Actions: View>: _RemoveGlobalActorIsolation, View {
    let label: Label
    let description: Description
    let actions: Actions

    public init(
        @ViewBuilder label: () -> Label,
        @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    public var body: some View {
        // The icon goes away when there is no room for it, and the rest scrolls.
        ViewThatFits(in: .vertical) {
            parts(showsIcon: true)
            ScrollView {
                parts(showsIcon: false)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    private func parts(showsIcon: Bool) -> some View {
        VStack(spacing: 12) {
            label
                .labelStyle(_UnavailableLabelStyle(showsIcon: showsIcon))
                .font(.largeTitle)
            description
            // Without actions, the room before them stays.
            VStack { actions }
                .frame(minWidth: 1)
        }
        .foregroundStyle(.secondary)
        .multilineTextAlignment(.center)
        .padding(20)
        .frame(maxWidth: 400)
        .frame(maxWidth: .infinity)
    }
}

/// The label of a view that has nothing to show: a large icon over a large title.
private struct _UnavailableLabelStyle: _RemoveGlobalActorIsolation, LabelStyle {
    let showsIcon: Bool

    func makeBody(configuration: LabelStyleConfiguration) -> some View {
        VStack(spacing: 22) {
            if showsIcon {
                configuration.icon
                    .font(.system(size: 36))
                    .foregroundStyle(.tertiary)
            }
            configuration.title
                .font(.largeTitle.bold())
        }
    }
}

extension ContentUnavailableView where Label == AtomicUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    /// Says what there is not, under an image of the app.
    public init(_ title: LocalizedStringKey, image name: String, description: Text? = nil) {
        self.init(label: { AtomicUI.Label(title, image: name) }, description: { description })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image name: String, description: Text? = nil) {
        self.init(label: { AtomicUI.Label(title, image: name) }, description: { description })
    }

    /// Says what there is not, under a symbol of the system.
    public init(_ title: LocalizedStringKey, systemImage name: String, description: Text? = nil) {
        self.init(label: { AtomicUI.Label(title, systemImage: name) }, description: { description })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage name: String, description: Text? = nil) {
        self.init(label: { AtomicUI.Label(title, systemImage: name) }, description: { description })
    }
}

/// The parts of the view that says that nothing was found (`SwiftUI.SearchUnavailableContent`).
public struct SearchUnavailableContent {
    public struct Label: _RemoveGlobalActorIsolation, View {
        let given: String?
        @Environment(\._searchedText) private var searched

        init(_ text: String?) { given = text }

        public var body: some View {
            let text = given ?? searched
            AtomicUI.Label(text.isEmpty ? "No Results" : "No Results for “\(text)”", systemImage: "magnifyingglass")
        }
    }

    public struct Description: _RemoveGlobalActorIsolation, View {
        public var body: some View { Text("Check the spelling or try a new search.") }
    }

    public struct Actions: _RemoveGlobalActorIsolation, View {
        public var body: some View { EmptyView() }
    }
}

extension ContentUnavailableView
where Label == SearchUnavailableContent.Label, Description == SearchUnavailableContent.Description,
      Actions == SearchUnavailableContent.Actions {
    /// Says that what is being searched for was not found (`SwiftUI.ContentUnavailableView.search`).
    public static var search: ContentUnavailableView<Label, Description, Actions> { found(nil) }

    /// Says that `text` was not found (`SwiftUI.ContentUnavailableView.search(text:)`).
    public static func search(text: String) -> ContentUnavailableView<Label, Description, Actions> { found(text) }

    private static func found(_ text: String?) -> Self {
        Self(label: { SearchUnavailableContent.Label(text) }, description: { SearchUnavailableContent.Description() },
             actions: { SearchUnavailableContent.Actions() })
    }
}

// MARK: - ContextMenu & Modifiers

/// A container that defines a contextual menu (`SwiftUI.ContextMenu`).
public struct ContextMenu<MenuItems: View>: _RemoveGlobalActorIsolation, View {
    public let menuItems: MenuItems

    public init(@ViewBuilder menuItems: () -> MenuItems) {
        self.menuItems = menuItems()
    }

    public var body: some View {
        menuItems
    }
}

// MARK: - ActionSheet

/// A representation of an action sheet presentation (`SwiftUI.ActionSheet`).
public struct ActionSheet: Sendable {
    public struct Button: Sendable {
        public let label: Text
        public let action: (@Sendable () -> Void)?

        public static func `default`(_ label: Text, action: (@Sendable () -> Void)? = nil) -> Button {
            Button(label: label, action: action)
        }

        public static func cancel(_ label: Text = Text("Cancel"), action: (@Sendable () -> Void)? = nil) -> Button {
            Button(label: label, action: action)
        }

        public static func destructive(_ label: Text, action: (@Sendable () -> Void)? = nil) -> Button {
            Button(label: label, action: action)
        }
    }

    public let title: Text
    public let message: Text?
    public let buttons: [Button]

    public init(title: Text, message: Text? = nil, buttons: [Button] = []) {
        self.title = title
        self.message = message
        self.buttons = buttons
    }
}
