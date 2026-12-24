@_spi(Host) import AtomicCore

/// Internal protocol for triggering toggle actions from hosting containers.
public protocol _ToggleActionTrigger {
    @MainActor func _triggerToggle()
}

/// A control that toggles between on and off states (`SwiftUI.Toggle`).
public struct Toggle<Label: View>: _RemoveGlobalActorIsolation, View, _ToggleActionTrigger {
    @Environment(\.toggleStyle) private var toggleStyle: any ToggleStyle
    @Environment(\._isInMenu) private var isInMenu
    @Binding private var isOn: Bool
    private let label: Label
    /// Whether the values it stands for are not all the same.
    private var isMixed: () -> Bool = { false }
    /// The style that draws the toggle it was made from, if a style made it.
    private var styleInUse: Any.Type?

    public init(isOn: Binding<Bool>, @ViewBuilder label: () -> Label) {
        self._isOn = isOn
        self.label = label()
    }

    /// A toggle for several values at once: on when all are, and with a mark of its own when only some are
    /// (`SwiftUI.Toggle.init(sources:isOn:label:)`).
    public init<C: RandomAccessCollection>(
        sources: C, isOn: KeyPath<C.Element, Binding<Bool>>, @ViewBuilder label: () -> Label
    ) {
        nonisolated(unsafe) let (sources, path) = (sources, isOn)
        self.init(isOn: Binding(
            get: { sources.allSatisfy { $0[keyPath: path].wrappedValue } },
            set: { value in sources.forEach { $0[keyPath: path].wrappedValue = value } }), label: label)
        isMixed = {
            guard let first = sources.first?[keyPath: path].wrappedValue else { return false }
            return sources.contains { $0[keyPath: path].wrappedValue != first }
        }
    }

    public init(_ titleKey: LocalizedStringKey, isOn: Binding<Bool>) where Label == Text {
        self.init(isOn: isOn) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, isOn: Binding<Bool>) where Label == Text {
        self.init(isOn: isOn) { Text(title) }
    }

    public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) where Label == Text {
        self.init(sources: sources, isOn: isOn) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol, C: RandomAccessCollection>(
        _ title: S, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) where Label == Text {
        self.init(sources: sources, isOn: isOn) { Text(title) }
    }

    public init(_ titleKey: LocalizedStringKey, systemImage: String, isOn: Binding<Bool>)
    where Label == AtomicUI.Label<Text, Image> {
        self.init(isOn: isOn) { AtomicUI.Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, isOn: Binding<Bool>)
    where Label == AtomicUI.Label<Text, Image> {
        self.init(isOn: isOn) { AtomicUI.Label(title, systemImage: systemImage) }
    }

    public init<C: RandomAccessCollection>(
        _ titleKey: LocalizedStringKey, systemImage: String, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) where Label == AtomicUI.Label<Text, Image> {
        self.init(sources: sources, isOn: isOn) { AtomicUI.Label(titleKey, systemImage: systemImage) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol, C: RandomAccessCollection>(
        _ title: S, systemImage: String, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) where Label == AtomicUI.Label<Text, Image> {
        self.init(sources: sources, isOn: isOn) { AtomicUI.Label(title, systemImage: systemImage) }
    }

    /// The toggle a style is given, to draw it with something around (`SwiftUI.Toggle.init(_:)`).
    public init(_ configuration: ToggleStyleConfiguration) where Label == ToggleStyleConfiguration.Label {
        self.init(isOn: configuration.$isOn) { configuration.label }
        let mixed = configuration.isMixed
        isMixed = { mixed }
        styleInUse = configuration.styleInUse
    }

    public var body: some View {
        if isInMenu {
            let binding = $isOn
            return AnyView(label._menuItem(.init(mark: isMixed() ? .mixed : isOn ? .on : nil),
                                           isSplit: _viewSplits(Label.self)) { binding.wrappedValue.toggle() })
        }
        var configuration = ToggleStyleConfiguration(isOn: $isOn, label: ToggleStyleConfiguration.Label(_ControlLabel(label)))
        configuration.isMixed = isMixed()
        configuration.hasDetail = _viewSplits(Label.self)
        // A style that shows a toggle of its own gets the default one inside.
        let style: any ToggleStyle = styleInUse == type(of: toggleStyle) ? DefaultToggleStyle() : toggleStyle
        configuration.styleInUse = type(of: style)
        func open<Style: ToggleStyle>(_ style: Style) -> AnyView {
            AnyView(style.makeBody(configuration: configuration)._standardSpacing())
        }
        return _openExistential(style, do: open)
    }

    /// Toggles the underlying state binding.
    @MainActor @preconcurrency
    public func toggle() {
        isOn.toggle()
    }

    @MainActor @preconcurrency
    public func _triggerToggle() {
        toggle()
    }
}
