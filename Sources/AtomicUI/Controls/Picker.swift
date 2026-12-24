@_spi(Host) import AtomicCore

/// A control for selecting from a set of mutually exclusive values (`SwiftUI.Picker`).
public struct Picker<Label: View, SelectionValue: Hashable, Content: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.pickerStyle) private var pickerStyle: any PickerStyle
    @Environment(\._isInMenu) private var isInMenu
    @Environment(\.labelsHidden) private var labelsHidden
    @Environment(\._paletteSelectionEffect) private var paletteEffect
    @Binding private var selection: SelectionValue
    @State private var pressedOption: AnyHashable?
    @State private var hoveredOption: AnyHashable?
    private let label: Label
    private let content: Content

    private var currentValueLabel: AnyView?

    public init(
        selection: Binding<SelectionValue>, @ViewBuilder label: () -> Label, @ViewBuilder content: () -> Content
    ) {
        self._selection = selection
        self.label = label()
        self.content = content()
    }

    public init(
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label
    ) {
        self.init(selection: selection, label: label, content: content)
    }

    public init(
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label,
        @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(selection: selection, label: label, content: content)
        self.currentValueLabel = AnyView(currentValueLabel())
    }

    /// A picker for several values at once, that shows the first one (`SwiftUI.Picker.init(sources:selection:content:label:)`).
    public init<C: RandomAccessCollection>(
        sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        nonisolated(unsafe) let (sources, path) = (sources, selection)
        guard let first = sources.first?[keyPath: path] else { preconditionFailure("A picker needs a value to pick") }
        self.init(selection: Binding(
            get: { first.wrappedValue }, set: { value in sources.forEach { $0[keyPath: path].wrappedValue = value } }),
            label: label, content: content)
    }

    public init<C: RandomAccessCollection>(
        sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(sources: sources, selection: selection, content: content, label: label)
        self.currentValueLabel = AnyView(currentValueLabel())
    }

    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(selection: selection, content: content, label: { Text(titleKey) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(selection: selection, content: content, label: { Text(title) })
    }

    public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(sources: sources, selection: selection, content: content, label: { Text(titleKey) })
    }

    @_disfavoredOverload
    public init<C: RandomAccessCollection, S: StringProtocol>(
        _ title: S, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.init(sources: sources, selection: selection, content: content, label: { Text(title) })
    }

    public init(
        _ titleKey: LocalizedStringKey, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where Label == Text {
        self.init(selection: selection, content: content, label: { Text(titleKey) }, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where Label == Text {
        self.init(selection: selection, content: content, label: { Text(title) }, currentValueLabel: currentValueLabel)
    }

    public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where Label == Text {
        self.init(sources: sources, selection: selection, content: content, label: { Text(titleKey) }, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<C: RandomAccessCollection, S: StringProtocol>(
        _ title: S, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where Label == Text {
        self.init(sources: sources, selection: selection, content: content, label: { Text(title) }, currentValueLabel: currentValueLabel)
    }

    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(titleKey, systemImage: systemImage) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(title, systemImage: systemImage) })
    }

    public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(titleKey, systemImage: systemImage) })
    }

    @_disfavoredOverload
    public init<C: RandomAccessCollection, S: StringProtocol>(
        _ title: S, systemImage: String, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(title, systemImage: systemImage) })
    }

    public init(
        _ titleKey: LocalizedStringKey, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(titleKey, systemImage: systemImage) }, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(title, systemImage: systemImage) }, currentValueLabel: currentValueLabel)
    }

    public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(titleKey, systemImage: systemImage) }, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<C: RandomAccessCollection, S: StringProtocol>(
        _ title: S, systemImage: String, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    )
    where Label == AtomicUI.Label<Text, Image> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(title, systemImage: systemImage) }, currentValueLabel: currentValueLabel)
    }

    /// The options as items of the menu it is in: in a menu of their own, or among the rest when the style says so.
    private var items: some View {
        let binding = $selection
        let options = content
            .environment(\._optionAppearance, .menuItem)
            ._optionSelection(_OptionSelection(selected: AnyHashable(selection)) { tag in
                if let value = tag.base as? SelectionValue { binding.wrappedValue = value }
            })
        return Group {
            if pickerStyle is InlinePickerStyle || pickerStyle is RadioGroupPickerStyle {
                VStack {
                    _MenuSeparator()
                    if !labelsHidden { label._menuHeader() }
                    options
                    _MenuSeparator()
                }
            } else {
                let isPalette = pickerStyle is PalettePickerStyle
                _Submenu(.init(isPalette: isPalette || pickerStyle is SegmentedPickerStyle)) {
                    if isPalette {
                        options.labelStyle(.titleAndIcon).environment(\._menuStateImages, paletteEffect.stateImages)
                    } else {
                        options
                    }
                } label: { label }
            }
        }
    }

    public var body: some View {
        if isInMenu { items } else { control }
    }

    private var control: some View {
        let title = String(describing: selection)
        let config = PickerStyleConfiguration(
            label: PickerStyleConfiguration.Label(_ControlLabel(label)),
            content: PickerStyleConfiguration.Content(content),
            selectedTitle: title
        )
        var choices = _OptionSelection(selected: AnyHashable(selection)) { tag in
            if let value = tag.base as? SelectionValue { selection = value }
        }
        choices.pressed = pressedOption
        choices.hovered = hoveredOption
        choices.press = { tag, inside in
            if inside { pressedOption = tag }
            else if pressedOption == tag { pressedOption = nil }
        }
        choices.hover = { tag, inside in
            if inside { hoveredOption = tag }
            else if hoveredOption == tag { hoveredOption = nil }
        }
        return AnyView(pickerStyle.makeBody(configuration: config))._optionSelection(choices)._standardSpacing()
    }

    /// Selects a new value.
    @MainActor @preconcurrency
    public func select(_ value: SelectionValue) {
        selection = value
    }
}

private extension PickerStyle {
    func makeBody(configuration: PickerStyleConfiguration) -> AnyView {
        let erased = (self as any PickerStyle)
        func open<S: PickerStyle>(_ style: S) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
        return _openExistential(erased, do: open)
    }
}
