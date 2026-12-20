import Foundation
@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
import AtomicRender
#endif

// MARK: - ColorPicker

/// A control used to select a color (`SwiftUI.ColorPicker`).
public struct ColorPicker<Label: View>: View {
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

    @Environment(\.labelsHidden) private var labelsHidden
    @Environment(\.colorScheme) private var colorScheme
    @State private var showsPanel = false

    public var body: AnyView {
        let selection = selection
        let supportsOpacity = supportsOpacity
        let showsPanel = $showsPanel
        let chosen = selection.wrappedValue
        let dark = colorScheme == .dark
        let wellFill = dark ? Color(white: 0.25) : Color.white
        let wellBorder = dark ? Color(white: 1, opacity: 0.18) : Color(white: 0, opacity: 0.16)
        let swatchBorder = dark ? Color(white: 0, opacity: 0.45) : Color(white: 0, opacity: 0.35)
        return AnyView(
            HStack(spacing: labelsHidden ? 0 : 8) {
                _HideableLabel(label)
                Button {
                    showsPanel.wrappedValue = true
                } label: {
                    ZStack {
                        RoundedRectangle(cornerRadius: 6)
                            .fill(wellFill)
                            .overlay(
                                RoundedRectangle(cornerRadius: 5.5)
                                    .stroke(wellBorder, lineWidth: 1)
                                    .padding(0.5)
                            )
                        RoundedRectangle(cornerRadius: 2.5)
                            .fill(chosen)
                            .overlay(
                                RoundedRectangle(cornerRadius: 2.5)
                                    .stroke(swatchBorder, lineWidth: 1)
                                    .padding(0.5)
                            )
                            .padding(3)
                    }
                    .frame(width: 44, height: 23)
                }
                .buttonStyle(.plain)
                .popover(isPresented: showsPanel) {
                    _ColorPickerPanel(selection: selection, supportsOpacity: supportsOpacity)
                }
            }
        )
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

/// A palette and a slider for each component of the selection.
struct _ColorPickerPanel: View {
    let selection: Binding<Color>
    let supportsOpacity: Bool

    var body: some View {
        let selection = selection
        func component(_ title: String, _ path: WritableKeyPath<Color, Double>) -> some View {
            HStack(spacing: 8) {
                Text(title)
                    .frame(width: 56, alignment: .leading)
                Slider(value: Binding(
                    get: { selection.wrappedValue[keyPath: path] },
                    set: { value in
                        var color = selection.wrappedValue
                        color[keyPath: path] = min(1, max(0, value))
                        selection.wrappedValue = color
                    }))
            }
        }
        return VStack(alignment: .leading, spacing: 8) {
            LazyVGrid(columns: Array(repeating: GridItem(.fixed(24), spacing: 6), count: 6), spacing: 6) {
                ForEach(Array(colorPickerPalette.enumerated()), id: \.offset) { _, color in
                    Button {
                        var chosen = color
                        if supportsOpacity { chosen.opacity = selection.wrappedValue.opacity }
                        selection.wrappedValue = chosen
                    } label: {
                        Circle().fill(color).frame(width: 22, height: 22)
                    }
                    .buttonStyle(.plain)
                }
            }
            component("Red", \.red)
            component("Green", \.green)
            component("Blue", \.blue)
            if supportsOpacity {
                component("Opacity", \.opacity)
            }
            #if os(macOS)
            Divider()
            Button("Show Colors…") {
                let initialColor = selection.wrappedValue
                let allowOpacity = supportsOpacity
                nonisolated(unsafe) let targetBinding = selection
                MainActor.assumeIsolated {
                    _NativeColorPanelBridge.shared.present(
                        initial: initialColor,
                        supportsOpacity: allowOpacity
                    ) { updated in
                        targetBinding.wrappedValue = updated
                    }
                }
            }
            .frame(maxWidth: .infinity, alignment: .center)
            #endif
        }
        .padding(10)
        .frame(width: 240)
    }
}

#if os(macOS)
@MainActor private final class _NativeColorPanelBridge: NSObject {
    static let shared = _NativeColorPanelBridge()
    private var onChange: ((Color) -> Void)?

    func present(initial: Color, supportsOpacity: Bool, onChange: @escaping (Color) -> Void) {
        self.onChange = onChange
        let panel = NSColorPanel.shared
        panel.showsAlpha = supportsOpacity
        panel.color = NSColor(srgbRed: initial.red, green: initial.green, blue: initial.blue, alpha: initial.opacity)
        panel.setTarget(self)
        panel.setAction(#selector(colorDidChange(_:)))
        panel.orderFront(nil)
    }

    @objc private func colorDidChange(_ sender: NSColorPanel) {
        guard let rgb = sender.color.usingColorSpace(.sRGB) else { return }
        onChange?(Color(
            red: Double(rgb.redComponent),
            green: Double(rgb.greenComponent),
            blue: Double(rgb.blueComponent),
            opacity: Double(rgb.alphaComponent)
        ))
    }
}
#endif

// MARK: - ControlGroup Styles & Protocol

/// A control group style that presents controls in a compact popup menu (`SwiftUI.CompactMenuControlGroupStyle`).
public struct CompactMenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        HStack(spacing: 4) {
            configuration.content
        }
        .controlSize(.small)
    }
}

/// A control group style that presents controls in a menu (`SwiftUI.MenuControlGroupStyle`).
public struct MenuControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        HStack(spacing: 6) {
            configuration.content
        }
    }
}

/// A control group style for navigation controls (`SwiftUI.NavigationControlGroupStyle`).
public struct NavigationControlGroupStyle: ControlGroupStyle {
    public init() {}
    public func makeBody(configuration: ControlGroupStyleConfiguration) -> some View {
        HStack(spacing: 2) {
            configuration.content
        }
        .buttonStyle(.borderless)
    }
}

/// A control group style that formats controls into a palette (`SwiftUI.PaletteControlGroupStyle`).
public struct PaletteControlGroupStyle: ControlGroupStyle {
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

// MARK: - LabeledControlGroupContent

/// Content wrapper for labeled control groups (`SwiftUI.LabeledControlGroupContent`).
public struct LabeledControlGroupContent<Label: View, Content: View>: View {
    public let label: Label
    public let content: Content

    public init(label: Label, content: Content) {
        self.label = label
        self.content = content
    }

    public var body: some View {
        HStack {
            label
            content
        }
    }
}

// MARK: - ControlGroup

/// A container that presents related controls together (`SwiftUI.ControlGroup`).
public struct ControlGroup<Content: View>: View {
    public let content: Content
    @Environment(\.controlSize) private var controlSize

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: AnyView {
        #if os(macOS)
        let size = controlSize
        return AnyView(
            Group(subviews: content) { subviews in
                let count = max(1, subviews.count)
                HStack(spacing: 0) {
                    ForEach(subviews) { subview in
                        subview
                            .frame(maxWidth: .infinity)
                    }
                }
                .environment(\._inControlGroup, true)
                .frame(height: size.segmentedMetrics.height)
                .background(
                    _NativeControlBezel(RenderControl(
                        .segmentedPicker, size: size.renderSize,
                        segments: count, selectedSegment: -1))
                )
            }
        )
        #else
        AnyView(
            HStack {
                content
            }
        )
        #endif
    }
}

// MARK: - DisclosureGroup

/// A view that shows or hides another content view (`SwiftUI.DisclosureGroup`).
public struct DisclosureGroup<Label: View, Content: View>: View {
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

    @Environment(\.colorScheme) private var colorScheme

    public var body: AnyView {
        let expanded = isExpanded
        let chevronColor = colorScheme == .dark
            ? Color(white: 1, opacity: 0.35)
            : Color(white: 0, opacity: 0.28)
        return AnyView(
            VStack(alignment: .leading, spacing: 4) {
                Button {
                    expanded.wrappedValue.toggle()
                } label: {
                    HStack(spacing: 2) {
                        Image(systemName: expanded.wrappedValue ? "chevron.down" : "chevron.right")
                            .font(.system(size: 10, weight: .semibold))
                            .foregroundColor(chevronColor)
                            .frame(width: 10)
                        label
                        Spacer(minLength: 0)
                    }
                }
                .buttonStyle(.plain)
                if expanded.wrappedValue {
                    VStack {
                        content
                    }
                    .frame(maxWidth: .infinity)
                }
            }
            .padding(.top, expanded.wrappedValue ? 4 : 0)
        )
    }
}

// MARK: - ContentUnavailableView

/// An interface element that indicates content is missing or unavailable (`SwiftUI.ContentUnavailableView`).
public struct ContentUnavailableView<LabelView: View, Description: View, Actions: View>: View {
    public let label: LabelView
    public let description: Description
    public let actions: Actions

    public init(
        @ViewBuilder label: () -> LabelView,
        @ViewBuilder description: () -> Description = { EmptyView() },
        @ViewBuilder actions: () -> Actions = { EmptyView() }
    ) {
        self.label = label()
        self.description = description()
        self.actions = actions()
    }

    public init<S: StringProtocol>(
        _ title: S,
        image: String? = nil,
        description: Description = EmptyView()
    ) where LabelView == Label<Text, Image>, Actions == EmptyView {
        self.label = Label(title: { Text(title) }, icon: { Image(image ?? "") })
        self.description = description
        self.actions = EmptyView()
    }

    public init<S: StringProtocol>(
        _ title: S,
        systemImage: String,
        description: Description = EmptyView()
    ) where LabelView == Label<Text, Image>, Actions == EmptyView {
        self.label = Label(title: { Text(title) }, icon: { Image(systemName: systemImage) })
        self.description = description
        self.actions = EmptyView()
    }

    @Environment(\.colorScheme) private var colorScheme

    public var body: AnyView {
        let secondary = colorScheme == .dark
            ? Color(white: 1, opacity: 0.50)
            : Color(white: 0, opacity: 0.50)
        return AnyView(
            VStack(spacing: 10) {
                label
                    .labelStyle(.titleOnly)
                    .font(.system(size: 26, weight: .bold))
                    .foregroundColor(secondary)
                if Description.self != EmptyView.self {
                    description
                        .font(.system(size: 13))
                        .foregroundColor(secondary)
                }
                if Actions.self != EmptyView.self {
                    actions
                }
            }
            .padding(.bottom, 40)
        )
    }
}

public extension ContentUnavailableView where LabelView == Label<Text, Image>, Description == Text, Actions == EmptyView {
    static func search(text: String) -> ContentUnavailableView<Label<Text, Image>, Text, EmptyView> {
        ContentUnavailableView(
            "No Results for '\(text)'",
            systemImage: "magnifyingglass",
            description: Text("Check the spelling or try a new search.")
        )
    }
}

// MARK: - ContextMenu & Modifiers

/// A container that defines a contextual menu (`SwiftUI.ContextMenu`).
public struct ContextMenu<MenuItems: View>: View {
    public let menuItems: MenuItems

    public init(@ViewBuilder menuItems: () -> MenuItems) {
        self.menuItems = menuItems()
    }

    public var body: some View {
        menuItems
    }
}

/// Modifiers for context menus on table rows.
public struct _ContextMenuTableRowModifier<Value: Identifiable>: _TableRowContentModifier {
    public typealias Content = TableRow<Value>
    public typealias Body = TableRow<Value>

    public init() {}
    public func body(content: TableRow<Value>) -> TableRow<Value> {
        content
    }
}

public struct _ContextMenuPreviewTableRowModifier<Value: Identifiable>: _TableRowContentModifier {
    public typealias Content = TableRow<Value>
    public typealias Body = TableRow<Value>

    public init() {}
    public func body(content: TableRow<Value>) -> TableRow<Value> {
        content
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
