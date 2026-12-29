import Foundation
import AtomicCore

/// A view that displays a root view and enables you to present additional views over the root view (`SwiftUI.NavigationStack`).
public struct NavigationStack<Root: View>: _RemoveGlobalActorIsolation, View {
    public let root: Root
    /// The path of the app, or `nil` when the stack keeps its own.
    private let external: _NavigationPathBinding?

    @State private var ownPath: [AnyHashable] = []
    /// The pages pushed by links that carry their destination, which are not part of the path.
    @State private var viewPages: [ViewPage] = []
    @State private var titles: [AnyHashable: String] = [:]
    /// The types of value that have a destination, to draw the pages again when one appears.
    @State private var destinationTypes: Set<ObjectIdentifier> = []
    @State private var navigator = Navigator()
    /// The pages that do not show the button that goes back.
    @State private var hidesBack: Set<AnyHashable> = []
    @Environment(\._usesWindowToolbar) private var usesWindowToolbar
    @Environment(\._isInSheet) private var isInSheet
    @Environment(\._detailStackHost) private var detailStackHost

    public init(@ViewBuilder root: () -> Root) {
        self.root = root()
        self.external = nil
    }

    public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) {
        self.root = root()
        self.external = _NavigationPathBinding(
            values: { path.wrappedValue.values(of: $0) },
            append: { path.wrappedValue.append(anyValue: $0) },
            keep: { path.wrappedValue.removeLast(max(0, path.wrappedValue.count - $0)) })
    }

    public init<Data: MutableCollection & RandomAccessCollection & RangeReplaceableCollection>(
        path: Binding<Data>,
        @ViewBuilder root: () -> Root
    ) where Data.Element: Hashable {
        self.root = root()
        self.external = _NavigationPathBinding(
            values: { _ in path.wrappedValue.map { AnyHashable($0) } },
            append: { value in
                if let element = value.base as? Data.Element {
                    path.wrappedValue.append(element)
                }
            },
            keep: { count in
                while path.wrappedValue.count > count {
                    path.wrappedValue.remove(at: path.wrappedValue.index(before: path.wrappedValue.endIndex))
                }
            })
    }

    public var body: some View {
        let navigator = self.navigator
        let path = external?.values(navigator.valueTypes) ?? ownPath
        // A page pushed by a link stays while the values under it do.
        let pushed = viewPages.filter { $0.depth <= path.count }
        var entries: [(id: AnyHashable, view: AnyView)] = []
        for depth in 0...path.count {
            for page in pushed where page.depth == depth {
                let view = page.presentation.flatMap { navigator.presented[$0] } ?? page.view
                entries.append((AnyHashable(page.id), view))
            }
            if depth < path.count {
                let _ = destinationTypes
                let value = path[depth]
                let type = ObjectIdentifier(Swift.type(of: value.base) as Any.Type)
                let view = navigator.destinations[type]?(value.base)
                entries.append((AnyHashable(ValuePage(depth: depth, value: value)), view ?? AnyView(EmptyView())))
            }
        }
        let external = self.external
        navigator.push = { view in
            let id = (viewPages.last?.id ?? 0) + 1
            viewPages = pushed + [ViewPage(id: id, depth: path.count, view: view)]
        }
        navigator.present = { presentation, dismissed in
            guard !viewPages.contains(where: { $0.presentation == presentation }) else { return }
            let id = (viewPages.last?.id ?? 0) + 1
            viewPages = pushed + [ViewPage(id: id, depth: path.count, view: AnyView(EmptyView()), presentation: presentation,
                                           dismissed: dismissed)]
        }
        navigator.withdraw = { presentation in
            if viewPages.contains(where: { $0.presentation == presentation }) {
                viewPages.removeAll { $0.presentation == presentation }
            }
        }
        navigator.pushValue = { value in
            viewPages = pushed
            if let external {
                external.append(value)
            } else {
                ownPath.append(value)
            }
        }
        navigator.pop = {
            if let last = pushed.last, last.depth == path.count {
                viewPages = pushed.dropLast()
                last.dismissed()
            } else if !path.isEmpty {
                viewPages = pushed
                if let external {
                    external.keep(path.count - 1)
                } else {
                    ownPath.removeLast()
                }
            }
        }
        let top = entries.last?.id
        #if os(macOS) || os(Windows)
        // On the Mac and Windows the title is the one of the window.
        let title = isInSheet ? titles[top ?? AnyHashable(RootPage())] ?? "" : ""
        #else
        let title = titles[top ?? AnyHashable(RootPage())] ?? ""
        #endif
        let pages = entries.map { NavigationPage(id: $0.id, view: $0.view, isActive: $0.id == top) }
        let goesBack = !pages.isEmpty && !hidesBack.contains(top ?? AnyHashable(RootPage()))
        let usesDetailHost = detailStackHost != nil && !isInSheet
        let ownerID = ObjectIdentifier(navigator)
        let activeDetailPage: AnyView? = usesDetailHost ? pages.last.map { page in
            AnyView(
                page.view
                    .environment(\.navigator, navigator)
                    .environment(\.dismiss, DismissAction {
                        MainActor.assumeIsolated { navigator.pop() }
                    })
                    .onPreferenceChange(NavigationTitleKey.self) { titles[page.id] = $0 }
                    .onPreferenceChange(BackButtonHiddenKey.self) {
                        if $0 { hidesBack.insert(page.id) } else { hidesBack.remove(page.id) }
                    }
            )
        } : nil
        return VStack(spacing: 0) {
            // In the window of a scene the button is in the toolbar.
            if isInSheet, goesBack || !title.isEmpty {
                _SheetTitleBar(title: title, goesBack: goesBack, action: navigator.pop)
            } else if !usesWindowToolbar, goesBack || !title.isEmpty {
                HStack(spacing: 8) {
                    if goesBack {
                        Button("‹ Back") { navigator.pop() }
                            .buttonStyle(.borderless)
                    }
                    Text(title).bold()
                    Spacer()
                }
                .padding(8)
            }
            // The pages below the top one stay, so that they keep their state.
            ZStack {
                root
                    .onPreferenceChange(NavigationTitleKey.self) { titles[AnyHashable(RootPage())] = $0 }
                    .modifier(_PageBars(isActive: pages.isEmpty))
                    ._page(isActive: usesDetailHost ? true : pages.isEmpty)
                if !usesDetailHost {
                    ForEach(pages) { page in
                        page.view
                            .environment(\.dismiss, DismissAction {
                                MainActor.assumeIsolated { navigator.pop() }
                            })
                            .onPreferenceChange(NavigationTitleKey.self) { titles[page.id] = $0 }
                            .onPreferenceChange(BackButtonHiddenKey.self) {
                                if $0 { hidesBack.insert(page.id) } else { hidesBack.remove(page.id) }
                            }
                            .modifier(_PageBars(isActive: page.isActive))
                            ._page(isActive: page.isActive)
                    }
                }
            }
            .onPreferenceChange(NavigationDestinationsKey.self) { destinationTypes.formUnion($0) }
        }
        .onAppear {
            if usesDetailHost {
                detailStackHost?.present(activeDetailPage, owner: ownerID)
            }
        }
        .onChange(of: top) { _, _ in
            if usesDetailHost {
                detailStackHost?.present(activeDetailPage, owner: ownerID)
            }
        }
        .onDisappear {
            detailStackHost?.clear(owner: ownerID)
        }
        .modifier(_BackInToolbar(isShown: usesWindowToolbar && goesBack, action: navigator.pop))
        .environment(\.navigator, navigator)
    }
}

/// Leaves in the bars of the window only what the page on top says.
private struct _PageBars: _RemoveGlobalActorIsolation, ViewModifier {
    let isActive: Bool

    func body(content: Content) -> some View {
        content
            .transformPreference(ToolbarItemsKey.self) { if !isActive { $0 = ToolbarItemsKey.defaultValue } }
            .transformPreference(ToolbarSettingsKey.self) { if !isActive { $0 = ToolbarSettingsKey.defaultValue } }
    }
}

/// The button that goes back to the page before, in the toolbar of the window as on the Mac.
private struct _BackInToolbar: _RemoveGlobalActorIsolation, ViewModifier {
    let isShown: Bool
    let action: () -> Void

    func body(content: Content) -> some View {
        content.toolbar {
            if isShown {
                ToolbarItem(placement: .navigation) {
                    Button(action: action) {
                        Image(systemName: "chevron.backward")
                            .font(.system(size: 15, weight: .medium))
                            .frame(width: 19, height: 28)
                            .contentShape(Rectangle())
                    }
                    .accessibilityLabel("Back")
                }
            }
        }
    }
}

extension EnvironmentValues {
    /// Whether what is said of the toolbar goes to the one of the window.
    @Entry var _usesWindowToolbar = false
}

/// The path of an app, whatever its type.
struct _NavigationPathBinding {
    let values: ([String: Any.Type]) -> [AnyHashable]
    let append: (AnyHashable) -> Void
    /// Removes what is beyond the first values of the path.
    let keep: (Int) -> Void
}

private struct RootPage: Hashable {}

private struct ValuePage: Hashable {
    let depth: Int
    let value: AnyHashable
}

private struct ViewPage {
    let id: Int
    /// How many values the path had under it.
    let depth: Int
    let view: AnyView
    var presentation: UUID?
    var dismissed: () -> Void = {}
}

/// A destination that has been presented.
struct NavigationPage: Identifiable {
    let id: AnyHashable
    let view: AnyView
    var isActive = true
}

/// What links tell the stack they are in. It stays the same object for as long as the stack does.
final class Navigator: @unchecked Sendable {
    var push: (AnyView) -> Void = { _ in }
    var pushValue: (AnyHashable) -> Void = { _ in }
    var pop: () -> Void = {}
    /// Whether what it shows takes the place of the next column, instead of covering what has the link.
    var isColumn = false
    /// The pages shown while a state says so, and what tells that state that the page has gone.
    var presented: [UUID: AnyView] = [:]
    var present: (UUID, @escaping () -> Void) -> Void = { _, _ in }
    var withdraw: (UUID) -> Void = { _ in }
    /// How to show each type of value, as the last `navigationDestination` for it said.
    var destinations: [ObjectIdentifier: (Any) -> AnyView] = [:]
    /// Those types, by the name they are saved under in a path.
    var valueTypes: [String: Any.Type] = [:]
}

private struct NavigatorKey: EnvironmentKey {
    static var defaultValue: Navigator? { nil }
}

extension EnvironmentValues {
    var navigator: Navigator? {
        get { self[NavigatorKey.self] }
        set { self[NavigatorKey.self] = newValue }
    }
}

struct NavigationDestinationsKey: PreferenceKey {
    static let defaultValue: Set<ObjectIdentifier> = []

    static func reduce(value: inout Set<ObjectIdentifier>, nextValue: () -> Set<ObjectIdentifier>) {
        value.formUnion(nextValue())
    }
}

/// Tells the stack around `content` how to show a type of value.
public struct _NavigationDestination<Content: View, Value: Hashable, Destination: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.navigator) private var navigator: Navigator?
    let content: Content
    let destination: (Value) -> Destination

    public var body: some View {
        let destination = destination
        let type = ObjectIdentifier(Value.self as Any.Type)
        navigator?.valueTypes[NavigationPath.name(of: Value.self)] = Value.self
        navigator?.destinations[type] = { value in
            if let value = value as? Value {
                AnyView(destination(value))
            } else {
                AnyView(EmptyView())
            }
        }
        return content.preference(key: NavigationDestinationsKey.self, value: [type])
    }
}

nonisolated extension View {
    /// Says what to show for the values of a type that are in the path of the stack (`SwiftUI.View.navigationDestination`).
    public func navigationDestination<Value: Hashable, Destination: View>(
        for data: Value.Type,
        @ViewBuilder destination: @escaping (Value) -> Destination
    ) -> _NavigationDestination<Self, Value, Destination> {
        _NavigationDestination(content: self, destination: destination)
    }
}

/// A view that controls a navigation presentation (`SwiftUI.NavigationLink`).
public struct NavigationLink<Label: View, Destination: View>: _RemoveGlobalActorIsolation, View {
    @Environment(\.navigator) private var navigator: Navigator?
    private let destination: Destination?
    private let value: AnyHashable?
    private let label: Label

    public init(
        destination: Destination,
        @ViewBuilder label: () -> Label
    ) {
        self.destination = destination
        self.value = nil
        self.label = label()
    }

    /// A link to what `destination` makes (`SwiftUI.NavigationLink.init(destination:label:)`).
    public init(@ViewBuilder destination: () -> Destination, @ViewBuilder label: () -> Label) {
        self.init(destination: destination(), label: label)
    }

    /// A link that adds a value to the path, for `navigationDestination` to show.
    public init<Value: Hashable>(
        value: Value?,
        @ViewBuilder label: () -> Label
    ) where Destination == Never {
        self.destination = nil
        self.value = value.map { AnyHashable($0) }
        self.label = label()
    }

    @Environment(\._formLayout) private var form
    @Environment(\._rowLinks) private var row

    public var body: some View {
        let navigator = navigator
        let isEnabled = _isEnabled(navigator)
        if let row {
            // The row does what a click on it asks for.
            let _ = row.links.found[row.tag] = self
            label.opacity(isEnabled || row.isSelectable && value != nil ? 1 : 0.5)
                .environment(\._rowLinks, nil)
        } else if form == .listRow {
            Button { _follow(navigator) } label: { label }
                .buttonStyle(.plain)
                .disabled(!isEnabled)
        } else if form == .grouped {
            // All of the row is the link, whatever the style of the buttons.
            Button { _follow(navigator) } label: { label }
                .buttonStyle(_FormLinkStyle())
                .disabled(!isEnabled)
        } else {
            Button { _follow(navigator) } label: { label }
                .disabled(!isEnabled)
        }
    }
}

/// A link in a row of a grouped form: its label, and an arrow at the end of the row.
struct _FormLinkStyle: ButtonStyle {
    func makeBody(configuration: Configuration) -> some View { Look(configuration: configuration) }

    private struct Look: _RemoveGlobalActorIsolation, View {
        let configuration: ButtonStyleConfiguration
        @Environment(\.navigationLinkIndicatorVisibility) private var indicator
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            HStack(spacing: 8) {
                configuration.label.frame(maxWidth: .infinity, alignment: .leading)
                if indicator != .hidden {
                    Image(systemName: "chevron.forward")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(HierarchicalShapeStyle.tertiary)
                        .accessibilityHidden(true)
                }
            }
            .opacity(isEnabled ? 1 : 0.5)
            .contentShape(Rectangle())
            .preference(key: _PressedRowKey.self, value: configuration.isPressed)
        }
    }
}

/// Whether what a row of a form holds asks for the look of a pressed row.
struct _PressedRowKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

extension EnvironmentValues {
    /// The row of a list that is this link, and follows it when it is chosen.
    @Entry var _rowLinks: _RowLinkPlace?
}

/// The links that are rows of a list, by the tags of the rows.
final class _RowLinks: @unchecked Sendable {
    var found: [AnyHashable: any _RowLink] = [:]
}

struct _RowLinkPlace {
    let links: _RowLinks
    let tag: AnyHashable
    /// Whether the list has something that the value of the link selects.
    let isSelectable: Bool
}

extension NavigationLink: _RowLink {
    var _linkedValue: AnyHashable? { value }

    func _isEnabled(_ navigator: Navigator?) -> Bool { navigator != nil && (destination != nil || value != nil) }

    func _follow(_ navigator: Navigator?) {
        if let destination {
            navigator?.push(AnyView(destination))
        } else if let value {
            navigator?.pushValue(value)
        }
    }
}

extension NavigationLink where Label == Text {
    public init(_ titleKey: LocalizedStringKey, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination()) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, @ViewBuilder destination: () -> Destination) {
        self.init(destination: destination()) { Text(title) }
    }

    public init(_ titleKey: LocalizedStringKey, destination: Destination) {
        self.init(destination: destination) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, destination: Destination) {
        self.init(destination: destination) { Text(title) }
    }
}

extension NavigationLink where Label == Text, Destination == Never {
    public init<Value: Hashable>(_ titleKey: LocalizedStringKey, value: Value?) {
        self.init(value: value) { Text(titleKey) }
    }

    @_disfavoredOverload
    public init<S: StringProtocol, Value: Hashable>(_ title: S, value: Value?) {
        self.init(value: value) { Text(title) }
    }
}
