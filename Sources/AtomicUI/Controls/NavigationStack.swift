import Foundation
import AtomicCore

/// A view that displays a root view and enables you to present additional views over the root view (`SwiftUI.NavigationStack`).
public struct NavigationStack<Root: View>: View {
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

    public init(@ViewBuilder root: () -> Root) {
        self.root = root()
        self.external = nil
    }

    public init(path: Binding<NavigationPath>, @ViewBuilder root: () -> Root) {
        self.root = root()
        self.external = _NavigationPathBinding(
            values: { path.wrappedValue.values },
            append: { path.wrappedValue.append(anyValue: $0) },
            keep: { path.wrappedValue.removeLast(max(0, path.wrappedValue.count - $0)) })
    }

    public init<Data: MutableCollection & RandomAccessCollection & RangeReplaceableCollection>(
        path: Binding<Data>,
        @ViewBuilder root: () -> Root
    ) where Data.Element: Hashable {
        self.root = root()
        self.external = _NavigationPathBinding(
            values: { path.wrappedValue.map { AnyHashable($0) } },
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
        let path = external?.values() ?? ownPath
        // A page pushed by a link stays while the values under it do.
        let pushed = viewPages.filter { $0.depth <= path.count }
        var entries: [(id: AnyHashable, view: AnyView)] = []
        for depth in 0...path.count {
            for page in pushed where page.depth == depth {
                let view = page.presentation.flatMap { navigator.presented[$0] } ?? page.view
                entries.append((AnyHashable(page.id), view))
            }
            if depth < path.count {
                let value = path[depth]
                let type = ObjectIdentifier(Swift.type(of: value.base) as Any.Type)
                let view = destinationTypes.contains(type) ? navigator.destinations[type]?(value.base) : nil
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
        let title = titles[top ?? AnyHashable(RootPage())] ?? ""
        let pages = entries.map { NavigationPage(id: $0.id, view: $0.view, isActive: $0.id == top) }
        return VStack(spacing: 0) {
            if !pages.isEmpty || !title.isEmpty {
                HStack(spacing: 8) {
                    if !pages.isEmpty, !hidesBack.contains(top ?? AnyHashable(RootPage())) {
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
                    ._page(isActive: pages.isEmpty)
                ForEach(pages) { page in
                    page.view
                        .environment(\.dismiss, DismissAction {
                            MainActor.assumeIsolated { navigator.pop() }
                        })
                        .onPreferenceChange(NavigationTitleKey.self) { titles[page.id] = $0 }
                        .onPreferenceChange(BackButtonHiddenKey.self) {
                            if $0 { hidesBack.insert(page.id) } else { hidesBack.remove(page.id) }
                        }
                        ._page(isActive: page.isActive)
                }
            }
            .onPreferenceChange(NavigationDestinationsKey.self) { destinationTypes = $0 }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(\.navigator, navigator)
    }
}

/// The path of an app, whatever its type.
struct _NavigationPathBinding {
    let values: () -> [AnyHashable]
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
    /// The pages shown while a state says so, and what tells that state that the page has gone.
    var presented: [UUID: AnyView] = [:]
    var present: (UUID, @escaping () -> Void) -> Void = { _, _ in }
    var withdraw: (UUID) -> Void = { _ in }
    /// How to show each type of value, as the last `navigationDestination` for it said.
    var destinations: [ObjectIdentifier: (Any) -> AnyView] = [:]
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
public struct _NavigationDestination<Content: View, Value: Hashable, Destination: View>: View {
    @Environment(\.navigator) private var navigator: Navigator?
    let content: Content
    let destination: (Value) -> Destination

    public var body: some View {
        let destination = destination
        let type = ObjectIdentifier(Value.self as Any.Type)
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

extension View {
    /// Says what to show for the values of a type that are in the path of the stack (`SwiftUI.View.navigationDestination`).
    public func navigationDestination<Value: Hashable, Destination: View>(
        for data: Value.Type,
        @ViewBuilder destination: @escaping (Value) -> Destination
    ) -> _NavigationDestination<Self, Value, Destination> {
        _NavigationDestination(content: self, destination: destination)
    }
}

/// A view that controls a navigation presentation (`SwiftUI.NavigationLink`).
public struct NavigationLink<Label: View, Destination: View>: View {
    public typealias Body = Button<Label>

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

    public init(
        _ titleKey: String,
        destination: Destination
    ) where Label == Text {
        self.destination = destination
        self.value = nil
        self.label = Text(titleKey)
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

    public init<Value: Hashable>(
        _ titleKey: String,
        value: Value?
    ) where Label == Text, Destination == Never {
        self.destination = nil
        self.value = value.map { AnyHashable($0) }
        self.label = Text(titleKey)
    }

    public var body: Button<Label> {
        let navigator = self.navigator
        let destination = self.destination
        let value = self.value
        return Button(action: {
            if let destination {
                navigator?.push(AnyView(destination))
            } else if let value {
                navigator?.pushValue(value)
            }
        }) {
            label
        }
    }
}
