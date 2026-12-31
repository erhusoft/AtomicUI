#if canImport(Darwin)
import AtomicCore
import CoreGraphics
import AtomicCoreTransferable
import Foundation

// The controls, columns and scenes whose title knows where it is translated (`LocalizedStringResource`). Each does what
// the one with a key does.

extension TextField where Label == Text {
    @_disfavoredOverload
    public init<F>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput?>, format: F, prompt: Text? = nil
    ) where F : ParseableFormatStyle, F.FormatOutput == String {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, format: format, prompt: prompt)
    }

    @_disfavoredOverload
    public init<F>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput>, format: F, prompt: Text? = nil
    ) where F : ParseableFormatStyle, F.FormatOutput == String {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, format: format, prompt: prompt)
    }

    @_disfavoredOverload
    public init<V>(_ titleResource: LocalizedStringResource, value: Binding<V>, formatter: Formatter, prompt: Text?) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, formatter: formatter, prompt: prompt)
    }

    @_disfavoredOverload
    public init<V>(_ titleResource: LocalizedStringResource, value: Binding<V>, formatter: Formatter) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, formatter: formatter)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, text: Binding<String>, axis: Axis) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text, axis: axis)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, text: Binding<String>, prompt: Text?, axis: Axis) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text, prompt: prompt, axis: axis)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, text: Binding<String>, prompt: Text?) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text, prompt: prompt)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, text: Binding<String>, selection: Binding<TextSelection?>,
        prompt: Text? = nil, axis: Axis? = nil
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text, selection: selection, prompt: prompt,
                  axis: axis)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, text: Binding<String>) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text)
    }
}

extension MenuBarExtra where Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, isInserted: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, isInserted: isInserted, content: content)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }
}

extension MenuBarExtra where Label == AtomicUI.Label<Text, Image> {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: String, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, isInserted: isInserted, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, isInserted: Binding<Bool>,
        @ViewBuilder content: () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, isInserted: isInserted,
                  content: content)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, image: String, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, content: content)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, content: content)
    }
}

extension TableColumn where RowValue == Sort.Compared, Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, sortUsing comparator: Sort,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, sortUsing: comparator, content: content)
    }
}

extension TableColumn where Sort == Never, Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: @escaping (RowValue) -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>) where Content == Text {
        self.init("\(titleResource)" as LocalizedStringKey, value: value)
    }
}

extension ProgressView where CurrentValueLabel == EmptyView {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource) where Label == Text {
        self.init("\(titleResource)" as LocalizedStringKey)
    }
}

extension ProgressView {
    @_disfavoredOverload
    public init<V>(
        _ titleResource: LocalizedStringResource, value: V?, total: V = 1.0
    ) where Label == Text, CurrentValueLabel == EmptyView, V : BinaryFloatingPoint {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, total: total)
    }
}

extension LabeledContent where Label == Text, Content : View {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }
}

extension LabeledContent where Label == Text, Content == Text {
    @_disfavoredOverload
    public init<S>(_ titleResource: LocalizedStringResource, value: S) where S : StringProtocol {
        self.init("\(titleResource)" as LocalizedStringKey, value: value)
    }

    @_disfavoredOverload
    public init<F>(
        _ titleResource: LocalizedStringResource, value: F.FormatInput, format: F
    ) where F : FormatStyle, F.FormatInput : Equatable, F.FormatOutput == String {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, format: format)
    }
}

extension Section where Parent : TableRowContent, Content : TableRowContent, Footer : TableRowContent {
    @_disfavoredOverload
    public init<V>(
        _ titleResource: LocalizedStringResource, @TableRowBuilder<V> content: () -> Content
    ) where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }
}

extension Section where Parent : TableRowContent, Content : TableRowContent {
    @_disfavoredOverload
    public init<V>(
        _ titleResource: LocalizedStringResource, isExpanded: Binding<Bool>,
        @TableRowBuilder<V> content: () -> Content
    ) where Parent == TableHeaderRowContent<V, Text>, Footer == EmptyTableRowContent<V>, V == Content.TableRowValue {
        self.init("\(titleResource)" as LocalizedStringKey, isExpanded: isExpanded, content: content)
    }
}

extension Toggle where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, isOn: Binding<Bool>) {
        self.init("\(titleResource)" as LocalizedStringKey, isOn: isOn)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, sources: C, isOn: KeyPath<C.Element, Binding<Bool>>
    ) where C : RandomAccessCollection {
        self.init("\(titleResource)" as LocalizedStringKey, sources: sources, isOn: isOn)
    }
}

extension Toggle where Label == AtomicUI.Label<Text, Image> {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, systemImage: String, isOn: Binding<Bool>) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, isOn: isOn)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, systemImage: String, sources: C,
        isOn: KeyPath<C.Element, Binding<Bool>>
    ) where C : RandomAccessCollection {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, sources: sources, isOn: isOn)
    }
}

extension TableColumn where Sort == KeyPathComparator<RowValue>, Label == Text {
    @_disfavoredOverload
    public init<V>(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, V>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V : Comparable {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init<V, C>(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, V>, comparator: C,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) where V == C.Compared, C : SortComparator {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator)
    }
}

extension Menu {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content) where Label == Text {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) where Label == Text {
        self.init("\(titleResource)" as LocalizedStringKey, content: content, primaryAction: primaryAction)
    }
}

extension Menu where Label == AtomicUI.Label<Text, Image> {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content,
        primaryAction: @escaping () -> Void
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, content: content,
                  primaryAction: primaryAction)
    }
}

extension SharePreview {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, image: Image, icon: Icon) {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, icon: icon)
    }
}

extension SharePreview where Image == Never {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, icon: Icon) {
        self.init("\(titleResource)" as LocalizedStringKey, icon: icon)
    }
}

extension SharePreview where Icon == Never {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, image: Image) {
        self.init("\(titleResource)" as LocalizedStringKey, image: image)
    }
}

extension SharePreview where Image == Never, Icon == Never {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource) {
        self.init("\(titleResource)" as LocalizedStringKey)
    }
}

extension NavigationLink where Destination == Never {
    @_disfavoredOverload
    public init<P>(_ titleResource: LocalizedStringResource, value: P?) where Label == Text, P : Hashable {
        self.init("\(titleResource)" as LocalizedStringKey, value: value)
    }

    @_disfavoredOverload
    public init<P>(
        _ titleResource: LocalizedStringResource, value: P?
    ) where Label == Text, P : Decodable, P : Encodable, P : Hashable {
        self.init("\(titleResource)" as LocalizedStringKey, value: value)
    }
}

extension Section where Parent == Text, Content : View, Footer == EmptyView {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, isExpanded: Binding<Bool>, @ViewBuilder content: () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, isExpanded: isExpanded, content: content)
    }
}

extension NavigationLink where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder destination: () -> Destination) {
        self.init("\(titleResource)" as LocalizedStringKey, destination: destination)
    }
}

extension Link where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, destination: URL) {
        self.init("\(titleResource)" as LocalizedStringKey, destination: destination)
    }
}

extension GroupBox where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }
}

extension AlertScene {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions
    ) where Message == EmptyView {
        self.init("\(titleResource)" as LocalizedStringKey, isPresented: isPresented, actions: actions)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
        @ViewBuilder message: () -> Message
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, isPresented: isPresented, actions: actions,
                  message: message)
    }

    @_disfavoredOverload
    public init<T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions
    ) where Message == EmptyView {
        self.init("\(titleResource)" as LocalizedStringKey, isPresented: isPresented, presenting: data,
                  actions: actions)
    }

    @_disfavoredOverload
    public init<T>(
        _ titleResource: LocalizedStringResource, isPresented: Binding<Bool>, presenting data: T?,
        @ViewBuilder actions: (T) -> Actions, @ViewBuilder message: (T) -> Message
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, isPresented: isPresented, presenting: data,
                  actions: actions, message: message)
    }
}

extension DisclosureGroup where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder content: @escaping () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, isExpanded: Binding<Bool>,
        @ViewBuilder content: @escaping () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, isExpanded: isExpanded, content: content)
    }
}

extension Picker where Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, content: content)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content
    ) where C : RandomAccessCollection {
        self.init("\(titleResource)" as LocalizedStringKey, sources: sources, selection: selection, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, content: content,
                  currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, sources: C, selection: KeyPath<C.Element, Binding<SelectionValue>>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) where C : RandomAccessCollection {
        self.init("\(titleResource)" as LocalizedStringKey, sources: sources, selection: selection,
                  content: content, currentValueLabel: currentValueLabel)
    }
}

extension Picker where Label == AtomicUI.Label<Text, Image> {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, selection: selection,
                  content: content)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, systemImage: String, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, sources: sources,
                  selection: selection, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, selection: Binding<SelectionValue>,
        @ViewBuilder content: () -> Content, @ViewBuilder currentValueLabel: () -> some View
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, selection: selection,
                  content: content, currentValueLabel: currentValueLabel)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, systemImage: String, sources: C,
        selection: KeyPath<C.Element, Binding<SelectionValue>>, @ViewBuilder content: () -> Content,
        @ViewBuilder currentValueLabel: () -> some View
    ) where C : RandomAccessCollection, C.Element == Binding<SelectionValue> {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, sources: sources,
                  selection: selection, content: content, currentValueLabel: currentValueLabel)
    }
}

extension Tab where Value : Hashable, Content : View, Label : View {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: String, value: Value, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: String, value: Value, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, value: value, role: role, content: content)
    }

    @_disfavoredOverload
    public init<T>(
        _ titleResource: LocalizedStringResource, image: String, value: T, @ViewBuilder content: () -> Content
    ) where Value == T?, Label == DefaultTabLabel, T : Hashable {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, value: value, content: content)
    }

    @_disfavoredOverload
    public init<T>(
        _ titleResource: LocalizedStringResource, image: String, value: T, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Value == T?, Label == DefaultTabLabel, T : Hashable {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, value: value, role: role, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, value: Value,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, value: Value, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, value: value, role: role,
                  content: content)
    }

    @_disfavoredOverload
    public init<T>(
        _ titleResource: LocalizedStringResource, systemImage: String, value: T, @ViewBuilder content: () -> Content
    ) where Value == T?, Label == DefaultTabLabel, T : Hashable {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, value: value, content: content)
    }

    @_disfavoredOverload
    public init<T>(
        _ titleResource: LocalizedStringResource, systemImage: String, value: T, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Value == T?, Label == DefaultTabLabel, T : Hashable {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, value: value, role: role,
                  content: content)
    }
}

extension Tab where Value == Never, Content : View, Label : View {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: String, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, image: String, role: TabRole?, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, image: image, role: role, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, role: TabRole?,
        @ViewBuilder content: () -> Content
    ) where Label == DefaultTabLabel {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, role: role, content: content)
    }
}

extension UtilityWindow {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, id: String, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, id: id, content: content)
    }
}

extension ControlGroup {
    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, @ViewBuilder content: () -> C
    ) where Content == LabeledControlGroupContent<C, Text>, C : View {
        self.init("\(titleResource)" as LocalizedStringKey, content: content)
    }

    @_disfavoredOverload
    public init<C>(
        _ titleResource: LocalizedStringResource, systemImage: String, @ViewBuilder content: () -> C
    ) where Content == LabeledControlGroupContent<C, AtomicUI.Label<Text, Image>>, C : View {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, content: content)
    }
}

extension WindowGroup {
    @_disfavoredOverload
    public init<D, C>(
        _ titleResource: LocalizedStringResource, id: String, for type: D.Type,
        @ViewBuilder content: @escaping (Binding<D?>) -> C
    ) where Content == PresentedWindowContent<D, C>, D : Decodable, D : Encodable, D : Hashable, C : View {
        self.init("\(titleResource)" as LocalizedStringKey, id: id, for: type, content: content)
    }

    @_disfavoredOverload
    public init<D, C>(
        _ titleResource: LocalizedStringResource, for type: D.Type, @ViewBuilder content: @escaping (Binding<D?>) -> C
    ) where Content == PresentedWindowContent<D, C>, D : Decodable, D : Encodable, D : Hashable, C : View {
        self.init("\(titleResource)" as LocalizedStringKey, for: type, content: content)
    }

    @_disfavoredOverload
    public init<D, C>(
        _ titleResource: LocalizedStringResource, id: String, for type: D.Type = D.self,
        @ViewBuilder content: @escaping (Binding<D>) -> C, defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C>, D : Decodable, D : Encodable, D : Hashable, C : View {
        self.init("\(titleResource)" as LocalizedStringKey, id: id, for: type, content: content,
                  defaultValue: defaultValue)
    }

    @_disfavoredOverload
    public init<D, C>(
        _ titleResource: LocalizedStringResource, for type: D.Type = D.self,
        @ViewBuilder content: @escaping (Binding<D>) -> C, defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C>, D : Decodable, D : Encodable, D : Hashable, C : View {
        self.init("\(titleResource)" as LocalizedStringKey, for: type, content: content, defaultValue: defaultValue)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, id: String, @ViewBuilder makeContent: @escaping () -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, id: id, content: makeContent)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @ViewBuilder makeContent: @escaping () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, content: makeContent)
    }
}

extension CommandMenu {
    @_disfavoredOverload
    public init(_ name: LocalizedStringResource, @ViewBuilder content: () -> Content) {
        self.init("\(name)" as LocalizedStringKey, content: content)
    }
}

extension SecureField where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, text: Binding<String>, prompt: Text?) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text, prompt: prompt)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, text: Binding<String>) {
        self.init("\(titleResource)" as LocalizedStringKey, text: text)
    }
}

extension ContentUnavailableView where Label == AtomicUI.Label<Text, Image>, Description == Text?, Actions == EmptyView {
    @_disfavoredOverload
    public init(_ title: LocalizedStringResource, image name: String, description: Text? = nil) {
        self.init("\(title)" as LocalizedStringKey, image: name, description: description)
    }

    @_disfavoredOverload
    public init(_ title: LocalizedStringResource, systemImage name: String, description: Text? = nil) {
        self.init("\(title)" as LocalizedStringKey, systemImage: name, description: description)
    }
}

extension ShareLink where Label == DefaultShareLinkLabel {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, items: Data, subject: Text? = nil, message: Text? = nil,
        preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, items: items, subject: subject, message: message,
                  preview: preview)
    }

    @_disfavoredOverload
    public init<I>(
        _ titleResource: LocalizedStringResource, item: I, subject: Text? = nil, message: Text? = nil,
        preview: SharePreview<PreviewImage, PreviewIcon>
    ) where Data == CollectionOfOne<I>, I : Transferable {
        self.init("\(titleResource)" as LocalizedStringKey, item: item, subject: subject, message: message,
                  preview: preview)
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel, Data.Element == URL {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init("\(titleResource)" as LocalizedStringKey, items: items, subject: subject, message: message)
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel, Data.Element == String {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init("\(titleResource)" as LocalizedStringKey, items: items, subject: subject, message: message)
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, item: URL, subject: Text? = nil, message: Text? = nil
    ) where Data == CollectionOfOne<URL> {
        self.init("\(titleResource)" as LocalizedStringKey, item: item, subject: subject, message: message)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, item: String, subject: Text? = nil, message: Text? = nil
    ) where Data == CollectionOfOne<String> {
        self.init("\(titleResource)" as LocalizedStringKey, item: item, subject: subject, message: message)
    }
}

extension DatePicker where Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>,
        displayedComponents: DatePickerComponents = [.hourAndMinute, .date]
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection,
                  displayedComponents: displayedComponents)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>, in range: ClosedRange<Date>,
        displayedComponents: DatePickerComponents = [.hourAndMinute, .date]
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, in: range,
                  displayedComponents: displayedComponents)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>, in range: PartialRangeFrom<Date>,
        displayedComponents: DatePickerComponents = [.hourAndMinute, .date]
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, in: range,
                  displayedComponents: displayedComponents)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<Date>, in range: PartialRangeThrough<Date>,
        displayedComponents: DatePickerComponents = [.hourAndMinute, .date]
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, in: range,
                  displayedComponents: displayedComponents)
    }
}

extension Stepper where Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, onIncrement: (() -> Void)?, onDecrement: (() -> Void)?,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, onIncrement: onIncrement, onDecrement: onDecrement,
                  onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<V>(
        _ titleResource: LocalizedStringResource, value: Binding<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V : Strideable {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, step: step,
                  onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<V>(
        _ titleResource: LocalizedStringResource, value: Binding<V>, in bounds: ClosedRange<V>, step: V.Stride = 1,
        onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where V : Strideable {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, in: bounds, step: step,
                  onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<F>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput>, step: F.FormatInput.Stride = 1,
        format: F, onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F : ParseableFormatStyle, F.FormatInput : BinaryFloatingPoint, F.FormatOutput == String {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, step: step, format: format,
                  onEditingChanged: onEditingChanged)
    }

    @_disfavoredOverload
    public init<F>(
        _ titleResource: LocalizedStringResource, value: Binding<F.FormatInput>, in bounds: ClosedRange<F.FormatInput>,
        step: F.FormatInput.Stride = 1, format: F, onEditingChanged: @escaping (Bool) -> Void = { _ in }
    ) where F : ParseableFormatStyle, F.FormatInput : BinaryFloatingPoint, F.FormatOutput == String {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, in: bounds, step: step,
                  format: format, onEditingChanged: onEditingChanged)
    }
}

extension Button where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, action: @escaping () -> Void) {
        self.init("\(titleResource)" as LocalizedStringKey, action: action)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, role: ButtonRole?, action: @escaping () -> Void) {
        self.init("\(titleResource)" as LocalizedStringKey, role: role, action: action)
    }
}

extension Button where Label == AtomicUI.Label<Text, Image> {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, systemImage: String, action: @escaping () -> Void) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, action: action)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, systemImage: String, role: ButtonRole?, action: @escaping () -> Void
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: systemImage, role: role, action: action)
    }
}

extension Label where Title == Text, Icon == Image {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, image name: String) {
        self.init("\(titleResource)" as LocalizedStringKey, image: name)
    }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, systemImage name: String) {
        self.init("\(titleResource)" as LocalizedStringKey, systemImage: name)
    }
}

extension ColorPicker where Label == Text {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, selection: Binding<Color>, supportsOpacity: Bool = true) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, supportsOpacity: supportsOpacity)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, selection: Binding<CoreGraphics.CGColor>,
        supportsOpacity: Bool = true
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, selection: selection, supportsOpacity: supportsOpacity)
    }
}

extension Window {
    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, id: String, @ViewBuilder content: () -> Content) {
        self.init("\(titleResource)" as LocalizedStringKey, id: id, content: content)
    }
}

extension TableColumn where RowValue : NSObject, Sort == SortDescriptor<RowValue>, Label == Text {
    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Bool>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Bool?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Double>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Double?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Float>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Float?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Int?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt8>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt8?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt16>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt16?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt32>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt32?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt64>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt64?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UInt?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Date>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, Date?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UUID>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, UUID?>,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String?>,
        comparator: String.StandardComparator = .localizedStandard,
        @ViewBuilder content: @escaping (RowValue) -> Content
    ) {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator, content: content)
    }

    @_disfavoredOverload
    public init(
        _ titleResource: LocalizedStringResource, value: KeyPath<RowValue, String>,
        comparator: String.StandardComparator = .localizedStandard
    ) where Content == Text {
        self.init("\(titleResource)" as LocalizedStringKey, value: value, comparator: comparator)
    }
}
#endif
