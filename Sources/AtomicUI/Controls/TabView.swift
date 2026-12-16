import AtomicCore

/// A view that switches between multiple child views using interactive user interface elements (`SwiftUI.TabView`).
public struct TabView<SelectionValue: Hashable, Content: View>: View {
    public typealias Body = VStack<TupleView<(Content, Spacer)>>

    public let selection: Binding<SelectionValue>?
    public let content: Content

    public init(
        selection: Binding<SelectionValue>? = nil,
        @ViewBuilder content: () -> Content
    ) {
        self.selection = selection
        self.content = content()
    }

    public var body: VStack<TupleView<(Content, Spacer)>> {
        VStack {
            content
            Spacer()
        }
    }
}

extension TabView where SelectionValue == Int {
    public init(@ViewBuilder content: () -> Content) {
        self.selection = nil
        self.content = content()
    }
}

public struct TabItemKey: PreferenceKey {
    public static let defaultValue: String = ""

    public static func reduce(value: inout String, nextValue: () -> String) {
        let next = nextValue()
        if !next.isEmpty {
            value = next
        }
    }
}

extension View {
    /// Sets the tab items for this view within a `TabView` (`SwiftUI.View.tabItem`).
    public func tabItem<V: View>(@ViewBuilder _ label: () -> V) -> ModifiedContent<Self, _PreferenceWritingModifier<TabItemKey>> {
        preference(key: TabItemKey.self, value: "\(V.self)")
    }
}
