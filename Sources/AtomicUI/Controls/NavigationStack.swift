import AtomicCore

/// A view that displays a root view and enables you to present additional views over the root view (`SwiftUI.NavigationStack`).
public struct NavigationStack<Root: View>: View {
    public let root: Root

    @State private var pages: [NavigationPage] = []
    /// The title of each page, the root being page zero.
    @State private var titles: [Int: String] = [:]
    @State private var navigator = Navigator()

    public init(@ViewBuilder root: () -> Root) {
        self.root = root()
    }

    public var body: some View {
        let navigator = self.navigator
        navigator.push = { view in
            let id = (pages.last?.id ?? 0) + 1
            titles[id] = nil
            pages.append(NavigationPage(id: id, view: view))
        }
        navigator.pop = {
            if !pages.isEmpty { pages.removeLast() }
        }
        let top = pages.last?.id ?? 0
        let title = titles[top] ?? ""
        return VStack(spacing: 0) {
            if !pages.isEmpty || !title.isEmpty {
                HStack(spacing: 8) {
                    if !pages.isEmpty {
                        Button("‹ Back") { navigator.pop() }
                    }
                    Text(title).bold()
                    Spacer()
                }
                .padding(8)
            }
            // The pages below the top one stay, so that they keep their state.
            ZStack {
                root
                    .onPreferenceChange(NavigationTitleKey.self) { titles[0] = $0 }
                    ._page(isActive: pages.isEmpty)
                ForEach(pages.map { NavigationPage(id: $0.id, view: $0.view, isActive: $0.id == top) }) { page in
                    page.view
                        .environment(\.dismiss, DismissAction {
                            MainActor.assumeIsolated { navigator.pop() }
                        })
                        .onPreferenceChange(NavigationTitleKey.self) { titles[page.id] = $0 }
                        ._page(isActive: page.isActive)
                }
            }
            .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
        .environment(\.navigator, navigator)
    }
}

/// A destination that has been presented.
struct NavigationPage: Identifiable {
    let id: Int
    let view: AnyView
    var isActive = true
}

/// What links tell the stack they are in. It stays the same object for as long as the stack does.
final class Navigator: @unchecked Sendable {
    var push: (AnyView) -> Void = { _ in }
    var pop: () -> Void = {}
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

/// A view that controls a navigation presentation (`SwiftUI.NavigationLink`).
public struct NavigationLink<Label: View, Destination: View>: View {
    public typealias Body = Button<Label>

    @Environment(\.navigator) private var navigator: Navigator?
    private let destination: Destination
    private let label: Label

    public init(
        destination: Destination,
        @ViewBuilder label: () -> Label
    ) {
        self.destination = destination
        self.label = label()
    }

    public init(
        _ titleKey: String,
        destination: Destination
    ) where Label == Text {
        self.destination = destination
        self.label = Text(titleKey)
    }

    public var body: Button<Label> {
        let navigator = self.navigator
        let destination = self.destination
        return Button(action: {
            navigator?.push(AnyView(destination))
        }) {
            label
        }
    }
}
