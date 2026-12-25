@_spi(Host) import AtomicCore

/// What a tab view needs to show one tab, or the header of a section of them.
public struct _TabSpec {
    var label: AnyView
    var content: AnyView?
    var tag: AnyHashable?
    var customizationID: String?
    var badge: Text?
    var isHidden = false
    var isDisabled = false
    var isSearch = false
    var placement = TabPlacement.automatic
    /// What the modifiers of the tab do to its label.
    var decorations: [(AnyView) -> AnyView] = []
    var isHeader: Bool { content == nil }
}

/// Content of a tab view (`SwiftUI.TabContent`).
@MainActor @preconcurrency public protocol TabContent<TabValue> {
    associatedtype TabValue: Hashable where Self.TabValue == Self.Body.TabValue
    associatedtype Body: TabContent
    @TabContentBuilder<TabValue> var body: Body { get }

    /// The tabs this content stands for, in order.
    nonisolated func _tabs() -> [_TabSpec]
}

nonisolated extension TabContent {
    public func _tabs() -> [_TabSpec] { Body.self == Self.self ? [] : _connected(self).body._tabs() }
}

nonisolated extension TabContent where Body == Self {
    public var body: Self { self }
}

/// Tab content of any kind (`SwiftUI.AnyTabContent`).
public struct AnyTabContent<TabValue: Hashable>: _RemoveGlobalActorIsolation, TabContent {
    public typealias Body = Self
    private let tabs: () -> [_TabSpec]

    public init<C: TabContent>(_ content: C) where C.TabValue == TabValue { tabs = content._tabs }

    public func _tabs() -> [_TabSpec] { tabs() }
}

/// A view and the item that chooses it in a tab view (`SwiftUI.Tab`).
public struct Tab<Value, Content, Label> {
    let value: Value?
    let role: TabRole?
    let content: Content
    let label: Label

    fileprivate init(_ value: Value?, _ role: TabRole?, _ content: Content, _ label: Label) {
        self.value = value
        self.role = role
        self.content = content
        self.label = label
    }
}

extension Tab: TabContent where Value: Hashable, Content: View, Label: View {
    public typealias TabValue = Value
    public typealias Body = Self

    public func _tabs() -> [_TabSpec] {
        [_TabSpec(label: AnyView(label), content: AnyView(content), tag: value.map { AnyHashable($0) },
                  isSearch: role == .search)]
    }
}

extension Tab where Value: Hashable, Content: View, Label: View {
    public init(_ titleKey: LocalizedStringKey, image: String, value: Value, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(value, role, content(), DefaultTabLabel(Text(titleKey), Image(image)))
    }

    public init(_ titleKey: LocalizedStringKey, systemImage: String, value: Value, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(value, role, content(), DefaultTabLabel(Text(titleKey), Image(systemName: systemImage)))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: String, value: Value, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(value, role, content(), DefaultTabLabel(Text(title), Image(image)))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, value: Value, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(value, role, content(), DefaultTabLabel(Text(title), Image(systemName: systemImage)))
    }

    public init<T: Hashable>(_ titleKey: LocalizedStringKey, image: String, value: T, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel, Value == T? {
        self.init(.some(value), role, content(), DefaultTabLabel(Text(titleKey), Image(image)))
    }

    public init<T: Hashable>(_ titleKey: LocalizedStringKey, systemImage: String, value: T, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel, Value == T? {
        self.init(.some(value), role, content(), DefaultTabLabel(Text(titleKey), Image(systemName: systemImage)))
    }

    @_disfavoredOverload
    public init<S: StringProtocol, T: Hashable>(_ title: S, image: String, value: T, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel, Value == T? {
        self.init(.some(value), role, content(), DefaultTabLabel(Text(title), Image(image)))
    }

    @_disfavoredOverload
    public init<S: StringProtocol, T: Hashable>(_ title: S, systemImage: String, value: T, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel, Value == T? {
        self.init(.some(value), role, content(), DefaultTabLabel(Text(title), Image(systemName: systemImage)))
    }

    public init(value: Value, role: TabRole? = nil, @ViewBuilder content: () -> Content) where Label == EmptyView {
        self.init(value, role, content(), EmptyView())
    }

    public init<T: Hashable>(value: T, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Value == T?, Label == EmptyView { self.init(.some(value), role, content(), EmptyView()) }

    public init(value: Value, role: TabRole? = nil, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(value, role, content(), label())
    }

    public init<T: Hashable>(value: T, role: TabRole? = nil, @ViewBuilder content: () -> Content,
                             @ViewBuilder label: () -> Label) where Value == T? {
        self.init(.some(value), role, content(), label())
    }
}

extension Tab where Value == Never, Content: View, Label: View {
    public init(_ titleKey: LocalizedStringKey, image: String, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(nil, role, content(), DefaultTabLabel(Text(titleKey), Image(image)))
    }

    public init(_ titleKey: LocalizedStringKey, systemImage: String, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(nil, role, content(), DefaultTabLabel(Text(titleKey), Image(systemName: systemImage)))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: String, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(nil, role, content(), DefaultTabLabel(Text(title), Image(image)))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, systemImage: String, role: TabRole? = nil, @ViewBuilder content: () -> Content)
    where Label == DefaultTabLabel {
        self.init(nil, role, content(), DefaultTabLabel(Text(title), Image(systemName: systemImage)))
    }

    public init(role: TabRole? = nil, @ViewBuilder content: () -> Content, @ViewBuilder label: () -> Label) {
        self.init(nil, role, content(), label())
    }

    public init(role: TabRole, @ViewBuilder content: () -> Content) where Label == DefaultTabLabel {
        self.init(nil, role, content(), DefaultTabLabel(Text("Search"), Image(systemName: "magnifyingglass")))
    }
}

/// Tabs under a header, in a tab view with a sidebar (`SwiftUI.TabSection`).
public struct TabSection<Header, Content, Footer, SelectionValue> {
    let header: Header
    let content: Content
}

extension TabSection: TabContent
where Header: View, Content: TabContent, Footer: View, SelectionValue == Content.TabValue {
    public typealias TabValue = Content.TabValue
    public typealias Body = Self

    public func _tabs() -> [_TabSpec] {
        (Header.self == EmptyView.self ? [] : [_TabSpec(label: AnyView(header))]) + content._tabs()
    }
}

extension TabSection where Header: View, Content: TabContent, SelectionValue == Content.TabValue, Footer == EmptyView {
    public init(@TabContentBuilder<SelectionValue> content: () -> Content, @ViewBuilder header: () -> Header) {
        self.init(header: header(), content: content())
    }

    public init(@TabContentBuilder<SelectionValue> content: () -> Content) where Header == EmptyView {
        self.init(header: EmptyView(), content: content())
    }

    public init(_ titleKey: LocalizedStringKey, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Header == Text { self.init(header: Text(titleKey), content: content()) }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Header == Text { self.init(header: Text(title), content: content()) }

    @_disfavoredOverload
    public init(_ titleResource: LocalizedStringResource, @TabContentBuilder<SelectionValue> content: () -> Content)
    where Header == Text { self.init(header: Text(titleResource), content: content()) }
}

extension ForEach where Data == Range<Int>, ID == Int, Content: TabContent {
    /// A tab for each number of a range that does not change.
    public init<Value>(_ data: Range<Int>, @TabContentBuilder<Value> content: @escaping (Int) -> Content)
    where Value == Content.TabValue {
        self.init(data, id: \.self, content: content)
    }
}

extension ForEach: TabContent where Content: TabContent {
    public typealias TabValue = Content.TabValue
    public typealias Body = Self

    public init<V>(_ data: Data, id: KeyPath<Data.Element, ID>,
                   @TabContentBuilder<V> content: @escaping (Data.Element) -> Content) where V == Content.TabValue {
        self.init(_data: data, id: id, content: content)
    }

    public init<V>(_ data: Data, @TabContentBuilder<V> content: @escaping (Data.Element) -> Content)
    where V == Content.TabValue, Data.Element: Identifiable, ID == Data.Element.ID {
        self.init(_data: data, id: \.id, content: content)
    }

    public func _tabs() -> [_TabSpec] { data.flatMap { content($0)._tabs() } }
}

extension Group: TabContent where Content: TabContent {
    public typealias TabValue = Content.TabValue
    public typealias Body = Self

    public init<V>(@TabContentBuilder<V> content: () -> Content) where V == Content.TabValue {
        self.init(_content: content())
    }

    public func _tabs() -> [_TabSpec] { content._tabs() }
}

extension Optional: TabContent where Wrapped: TabContent {
    public typealias TabValue = Wrapped.TabValue
    public typealias Body = Self
    public func _tabs() -> [_TabSpec] { self?._tabs() ?? [] }
}

extension _ConditionalContent: TabContent
where TrueContent: TabContent, FalseContent: TabContent, TrueContent.TabValue == FalseContent.TabValue {
    public typealias TabValue = TrueContent.TabValue
    public typealias Body = Self
    public func _tabs() -> [_TabSpec] {
        switch storage {
        case .trueContent(let content): content._tabs()
        case .falseContent(let content): content._tabs()
        }
    }
}

/// Several tabs, one after another (`SwiftUI._TupleTabContent`).
public struct _TupleTabContent<TabValue: Hashable, T>: _RemoveGlobalActorIsolation, TabContent {
    public typealias Body = Self
    public var value: T
    let tabs: () -> [_TabSpec]
    public func _tabs() -> [_TabSpec] { tabs() }
}

/// Builds the tabs of a tab view (`SwiftUI.TabContentBuilder`).
@resultBuilder
public struct TabContentBuilder<TabValue: Hashable> {
    /// The tabs of a tab view (`SwiftUI.TabContentBuilder.Content`).
    public struct Content<C: TabContent>: _RemoveGlobalActorIsolation, View, _TabSource {
        let content: C
        var specs: [_TabSpec] { content._tabs() }

        /// Only a tab view shows them.
        public var body: some View { EmptyView() }
    }

    public static func buildExpression<C: TabContent>(_ content: C) -> C where TabValue == C.TabValue { content }

    public static func buildBlock<C: TabContent>(_ content: C) -> C where TabValue == C.TabValue { content }

    public static func buildBlock<each C: TabContent>(_ content: repeat each C)
    -> _TupleTabContent<TabValue, (repeat each C)> {
        _TupleTabContent(value: (repeat each content)) {
            var all: [_TabSpec] = []
            repeat all += (each content)._tabs()
            return all
        }
    }

    public static func buildIf<C: TabContent>(_ content: C?) -> C? where TabValue == C.TabValue { content }

    public static func buildEither<T: TabContent, F: TabContent>(first: T) -> _ConditionalContent<T, F>
    where TabValue == T.TabValue, T.TabValue == F.TabValue { .init(storage: .trueContent(first)) }

    public static func buildEither<T: TabContent, F: TabContent>(second: F) -> _ConditionalContent<T, F>
    where TabValue == T.TabValue, T.TabValue == F.TabValue { .init(storage: .falseContent(second)) }

    public static func buildLimitedAvailability<C: TabContent>(_ content: C) -> AnyTabContent<TabValue>
    where TabValue == C.TabValue { AnyTabContent(content) }
}

protocol _TabSource {
    var specs: [_TabSpec] { get }
}

extension TabView {
    public init<C: TabContent>(selection: Binding<SelectionValue>, @TabContentBuilder<SelectionValue> content: () -> C)
    where Content == TabContentBuilder<SelectionValue>.Content<C> {
        self.selection = selection
        self.content = TabContentBuilder.Content(content: content())
    }

    public init<C: TabContent>(@TabContentBuilder<Never> content: () -> C)
    where SelectionValue == Never, Content == TabContentBuilder<Never>.Content<C> {
        self.selection = nil
        self.content = TabContentBuilder.Content(content: content())
    }
}

// MARK: - Modifiers

/// The tabs of `content`, changed.
private struct _ModifiedTab<Base: TabContent>: _RemoveGlobalActorIsolation, TabContent {
    typealias TabValue = Base.TabValue
    typealias Body = Self
    let base: Base
    let change: (inout _TabSpec) -> Void

    func _tabs() -> [_TabSpec] {
        base._tabs().map {
            var tab = $0
            change(&tab)
            return tab
        }
    }
}

nonisolated extension TabContent {
    private func changed(_ change: @escaping (inout _TabSpec) -> Void) -> some TabContent<TabValue> {
        _ModifiedTab(base: self, change: change)
    }

    private func decorated<V: View>(_ decorate: @escaping (AnyView) -> V) -> some TabContent<TabValue> {
        changed { $0.decorations.append { AnyView(decorate($0)) } }
    }

    /// Shows a number on the tab; none for zero (`SwiftUI.TabContent.badge(_:)`).
    public func badge(_ count: Int) -> some TabContent<TabValue> {
        changed { $0.badge = count == 0 ? nil : Text(verbatim: "\(count)") }
    }

    public func badge(_ label: Text?) -> some TabContent<TabValue> { changed { $0.badge = label } }

    public func badge(_ key: LocalizedStringKey) -> some TabContent<TabValue> { badge(Text(key)) }

    @_disfavoredOverload
    public func badge<S: StringProtocol>(_ label: S) -> some TabContent<TabValue> { badge(Text(label)) }

    /// Takes the tab away (`SwiftUI.TabContent.hidden(_:)`).
    public func hidden(_ hidden: Bool = true) -> some TabContent<TabValue> {
        changed { $0.isHidden = $0.isHidden || hidden }
    }

    /// Keeps the tab from being chosen (`SwiftUI.TabContent.disabled(_:)`).
    public func disabled(_ disabled: Bool) -> some TabContent<TabValue> {
        changed { $0.isDisabled = $0.isDisabled || disabled }
    }

    /// Names the tab in what the person chose about the tab view (`SwiftUI.TabContent.customizationID(_:)`).
    public func customizationID(_ id: String) -> some TabContent<TabValue> { changed { $0.customizationID = id } }

    public func customizationBehavior(_ behavior: TabCustomizationBehavior, for placements: AdaptableTabBarPlacement...)
    -> some TabContent<TabValue> { changed { if behavior == .disabled { $0.customizationID = nil } } }

    public func defaultVisibility(_ visibility: Visibility, for placements: AdaptableTabBarPlacement...)
    -> some TabContent<TabValue> { changed { if visibility == .hidden { $0.isHidden = true } } }

    /// Where the tab shows when the view can have a sidebar (`SwiftUI.TabContent.tabPlacement(_:)`).
    public func tabPlacement(_ placement: TabPlacement) -> some TabContent<TabValue> { changed { $0.placement = placement } }

    /// Opens a menu on the tab (`SwiftUI.TabContent.contextMenu(menuItems:)`).
    public func contextMenu<M: View>(@ViewBuilder menuItems: () -> M) -> some TabContent<TabValue> {
        let items = menuItems()
        return decorated { $0.contextMenu { items } }
    }

    #if canImport(CoreTransferable)
    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some TabContent<TabValue> {
        decorated { $0.draggable(payload()) }
    }

    public func dropDestination<T: Transferable>(for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void)
    -> some TabContent<TabValue> {
        decorated {
            $0.dropDestination(for: T.self) { items, _ in
                action(items)
                return !items.isEmpty
            }
        }
    }
    #endif

    public func accessibilityLabel(_ label: Text, isEnabled: Bool = true) -> some TabContent<TabValue> {
        decorated { $0.accessibilityLabel(label, isEnabled: isEnabled) }
    }

    public func accessibilityValue(_ valueDescription: Text, isEnabled: Bool = true) -> some TabContent<TabValue> {
        decorated { $0.accessibilityValue(valueDescription, isEnabled: isEnabled) }
    }

    public func accessibilityHint(_ hint: Text, isEnabled: Bool = true) -> some TabContent<TabValue> {
        decorated { $0.accessibilityHint(hint, isEnabled: isEnabled) }
    }

    public func accessibilityIdentifier(_ identifier: String, isEnabled: Bool = true) -> some TabContent<TabValue> {
        decorated { $0.accessibilityIdentifier(identifier, isEnabled: isEnabled) }
    }

    public func popover<C: View>(isPresented: Binding<Bool>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds),
                                 arrowEdge: Edge? = nil, @ViewBuilder content: @escaping () -> C)
    -> some TabContent<TabValue> {
        decorated { $0.popover(isPresented: isPresented, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge, content: content) }
    }

    public func popover<Item: Identifiable, C: View>(
        item: Binding<Item?>, attachmentAnchor: PopoverAttachmentAnchor = .rect(.bounds), arrowEdge: Edge? = nil,
        @ViewBuilder content: @escaping (Item) -> C
    ) -> some TabContent<TabValue> {
        decorated { $0.popover(item: item, attachmentAnchor: attachmentAnchor, arrowEdge: arrowEdge, content: content) }
    }

    /// Actions under the row of the tab in a sidebar, when it is swiped (`SwiftUI.TabContent.swipeActions(edge:allowsFullSwipe:content:)`).
    public func swipeActions<C: View>(edge: HorizontalEdge = .trailing, allowsFullSwipe: Bool = true,
                                      @ViewBuilder content: () -> C) -> some TabContent<TabValue> {
        let actions = content()
        return decorated { $0.swipeActions(edge: edge, allowsFullSwipe: allowsFullSwipe) { actions } }
    }

    /// Whether what is dragged over the tab for a while chooses it (`SwiftUI.TabContent.springLoadingBehavior(_:)`).
    public func springLoadingBehavior(_ behavior: SpringLoadingBehavior) -> some TabContent<TabValue> {
        decorated { $0.springLoadingBehavior(behavior) }
    }

    public func accessibilityInputLabels(_ inputLabels: [Text], isEnabled: Bool = true) -> some TabContent<TabValue> {
        decorated { $0.accessibilityInputLabels(isEnabled ? inputLabels : []) }
    }

    @_disfavoredOverload
    public func accessibilityInputLabels<S: StringProtocol>(_ inputLabels: [S], isEnabled: Bool = true) -> some TabContent<TabValue> {
        accessibilityInputLabels(inputLabels.map { Text($0) }, isEnabled: isEnabled)
    }

    public func accessibilityInputLabels(_ inputLabelKeys: [LocalizedStringKey], isEnabled: Bool = true) -> some TabContent<TabValue> {
        accessibilityInputLabels(inputLabelKeys.map { Text($0) }, isEnabled: isEnabled)
    }
}

extension TabSection where Header: View, Content: TabContent, Footer: View, SelectionValue == Content.TabValue {
    /// Actions for the whole section, in the menu of its header (`SwiftUI.TabSection.sectionActions(content:)`).
    public func sectionActions<C: View>(@ViewBuilder content: () -> C) -> some TabContent<SelectionValue> {
        let actions = content()
        return _ModifiedTab(base: self) { tab in
            if tab.isHeader { tab.decorations.append { AnyView($0.contextMenu { actions }) } }
        }
    }
}

// MARK: - Customization

/// The customization behavior of tabs (`SwiftUI.TabCustomizationBehavior`).
public struct TabCustomizationBehavior: Sendable, Hashable {
    private let isDisabled: Bool
    public static let automatic = TabCustomizationBehavior(isDisabled: false)
    public static let reorderable = TabCustomizationBehavior(isDisabled: false)
    public static let disabled = TabCustomizationBehavior(isDisabled: true)
}

/// What the person chose about the tabs of a tab view (`SwiftUI.TabViewCustomization`).
public struct TabViewCustomization: Equatable, Sendable, Codable {
    private var sections: [String: [String]] = [:]
    private var hidden: [String: Bool] = [:]

    public init() {}

    public struct TabCustomization: Equatable, Sendable {
        public var sidebarVisibility: Visibility = .automatic
        public var tabBarVisibility: Visibility = .automatic
    }

    public struct SectionCustomization: Equatable, Sendable {
        public fileprivate(set) var tabOrder: [String]?
        public mutating func resetTabOrder() { tabOrder = nil }
    }

    public subscript(tab id: String) -> TabCustomization {
        get { TabCustomization(sidebarVisibility: self[sidebarVisibility: id]) }
        set { self[sidebarVisibility: id] = newValue.sidebarVisibility }
    }

    public subscript(section id: String) -> SectionCustomization {
        get { SectionCustomization(tabOrder: sections[id]) }
        set { sections[id] = newValue.tabOrder }
    }

    public subscript(sectionID id: String) -> [String]? { sections[id] }

    public subscript(sidebarVisibility id: String) -> Visibility {
        get { hidden[id].map { $0 ? .hidden : .visible } ?? .automatic }
        set { hidden[id] = newValue == .automatic ? nil : newValue == .hidden }
    }

    public mutating func resetVisibility() { hidden = [:] }
    public mutating func resetSectionOrder() { sections = [:] }
    public mutating func resetSectionOrder(for sectionID: String) { sections[sectionID] = nil }
}

private struct TabCustomizationKey: EnvironmentKey {
    static var defaultValue: Binding<TabViewCustomization>? { nil }
}

extension EnvironmentValues {
    var _tabCustomization: Binding<TabViewCustomization>? {
        get { self[TabCustomizationKey.self] }
        set { self[TabCustomizationKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Lets the person show and hide the tabs that have a name, and keeps it (`SwiftUI.View.tabViewCustomization(_:)`).
    nonisolated public func tabViewCustomization(_ customization: Binding<TabViewCustomization>?) -> some View {
        environment(\._tabCustomization, customization)
    }
}
