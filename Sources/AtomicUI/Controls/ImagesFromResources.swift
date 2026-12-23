#if canImport(DeveloperToolsSupport)
@_exported import DeveloperToolsSupport
import AtomicCore
import Foundation

// The controls with an image of an asset catalog, by the name Xcode gives it in code (`ImageResource`).

/// What a resource names. Its type says nothing of it but to the views of the system.
private func named(_ resource: Any) -> (name: String, bundle: Bundle?) {
    var name = "", bundle: Bundle?
    func read(_ value: Any) {
        for child in Mirror(reflecting: value).children {
            switch (child.label, child.value) {
            case let ("name", text as String): name = text
            case let ("bundle", found as Bundle): bundle = found
            default: read(child.value)
            }
        }
    }
    read(resource)
    return (name, bundle)
}

extension Image {
    /// An image of an asset catalog (`SwiftUI.Image.init(_:)`).
    public init(_ resource: ImageResource) {
        let (name, bundle) = named(resource)
        self.init(name, bundle: bundle)
    }
}

extension Color {
    /// A color of an asset catalog (`SwiftUI.Color.init(_:)`).
    public init(_ resource: ColorResource) {
        let (name, bundle) = named(resource)
        self.init(name, bundle: bundle)
    }
}

extension PointerStyle {
    /// A pointer made of an image of an asset catalog (`SwiftUI.PointerStyle.image(_:hotSpot:)`).
    public static func image(_ resource: ImageResource, hotSpot: UnitPoint) -> PointerStyle {
        .image(Image(resource), hotSpot: hotSpot)
    }
}

extension MenuBarExtra where Label == AtomicUI.Label<Text, Image> {
    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init(isInserted: isInserted, content: content) { AtomicUI.Label(titleResource, image: image) }
    }

    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content) { AtomicUI.Label(titleResource, image: image) }
    }
}

extension Toggle where Label == AtomicUI.Label<Text, Image> {
    public init(_ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: DeveloperToolsSupport.ImageResource, isOn: Binding<Bool>) {
        self.init(isOn: isOn) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource, isOn: Binding<Bool>
    ) {
        self.init(isOn: isOn) { AtomicUI.Label(titleResource, image: image) }
    }

    public init<C>(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, sources: C,
        isOn: KeyPath<C.Element, Binding<Bool>>
    ) where C : RandomAccessCollection {
        self.init(sources: sources, isOn: isOn) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol, C>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) where C : RandomAccessCollection {
        self.init(sources: sources, isOn: isOn) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource, sources: C,
        isOn: KeyPath<C.Element, Binding<Bool>>
    ) where C : RandomAccessCollection {
        self.init(sources: sources, isOn: isOn) { AtomicUI.Label(titleResource, image: image) }
    }
}

extension Menu where Label == AtomicUI.Label<Text, Image> {
    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content, label: { AtomicUI.Label(titleKey, image: image) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, @ViewBuilder content: () -> Content
    ) {
        self.init(content: content, label: { AtomicUI.Label(title, image: image) })
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> Content
    ) {
        self.init(content: content, label: { AtomicUI.Label(titleResource, image: image) })
    }

    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    ) {
        self.init(content: content, label: { AtomicUI.Label(titleKey, image: image) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init(content: content, label: { AtomicUI.Label(title, image: image) }, primaryAction: primaryAction)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> Content, primaryAction: @escaping () -> Void
    ) {
        self.init(content: content, label: { AtomicUI.Label(titleResource, image: image) },
                  primaryAction: primaryAction)
    }
}

extension Picker where Label == AtomicUI.Label<Text, Image> {
    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(titleKey, image: image) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(title, image: image) })
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content
    ) {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(titleResource, image: image) })
    }

    public init<C>(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(titleKey,
                  image: image) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol, C>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(title,
                  image: image) })
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content,
                  label: { AtomicUI.Label(titleResource, image: image) })
    }

    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(titleKey, image: image) },
                  currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(title, image: image) },
                  currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        selection: Binding<SelectionValue>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init(selection: selection, content: content, label: { AtomicUI.Label(titleResource,
                  image: image) }, currentValueLabel: currentValueLabel)
    }

    public init<C>(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(titleKey,
                  image: image) }, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, C>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content, label: { AtomicUI.Label(title,
                  image: image) }, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init(sources: sources, selection: selection, content: content,
                  label: { AtomicUI.Label(titleResource, image: image) }, currentValueLabel: currentValueLabel)
    }
}

extension ControlGroup {
    public init<C>(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, @ViewBuilder content: () -> C
    ) where Content == LabeledControlGroupContent<C, AtomicUI.Label<Text, Image>>, C : View {
        self.init(content: content) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol, C>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, @ViewBuilder content: () -> C
    ) where Content == LabeledControlGroupContent<C, AtomicUI.Label<Text, Image>>, C : View {
        self.init(content: content) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        @ViewBuilder content: () -> C
    ) where Content == LabeledControlGroupContent<C, AtomicUI.Label<Text, Image>>, C : View {
        self.init(content: content) { AtomicUI.Label(titleResource, image: image) }
    }
}

extension Button where Label == AtomicUI.Label<Text, Image> {
    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, action: @escaping () -> Void
    ) {
        self.init(action: action) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, action: @escaping () -> Void
    ) {
        self.init(action: action) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource,
        action: @escaping () -> Void
    ) {
        self.init(action: action) { AtomicUI.Label(titleResource, image: image) }
    }

    public init(
        _ titleKey: LocalizedStringKey, image: DeveloperToolsSupport.ImageResource, role: ButtonRole?,
        action: @escaping () -> Void
    ) {
        self.init(role: role, action: action) { AtomicUI.Label(titleKey, image: image) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(
        _ title: S, image: DeveloperToolsSupport.ImageResource, role: ButtonRole?, action: @escaping () -> Void
    ) {
        self.init(role: role, action: action) { AtomicUI.Label(title, image: image) }
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: DeveloperToolsSupport.ImageResource, role: ButtonRole?,
        action: @escaping () -> Void
    ) {
        self.init(role: role, action: action) { AtomicUI.Label(titleResource, image: image) }
    }
}

extension Label where Title == Text, Icon == Image {
    public init(_ titleKey: LocalizedStringKey, image resource: DeveloperToolsSupport.ImageResource) {
        self.init { Text(titleKey) } icon: { Image(resource) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image resource: DeveloperToolsSupport.ImageResource) {
        self.init { Text(title) } icon: { Image(resource) }
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, image resource: DeveloperToolsSupport.ImageResource) {
        self.init { Text(titleResource) } icon: { Image(resource) }
    }
}
#endif
