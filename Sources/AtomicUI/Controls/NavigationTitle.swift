import AtomicCore

public struct NavigationTitleKey: PreferenceKey {
    public static let defaultValue: String = ""

    public static func reduce(value: inout String, nextValue: () -> String) {
        let next = nextValue()
        if !next.isEmpty {
            value = next
        }
    }
}

nonisolated extension View {
    /// Configures the view's title for purposes of navigation (`SwiftUI.View.navigationTitle`).
    public func navigationTitle<S: StringProtocol>(_ title: S) -> ModifiedContent<Self, _PreferenceWritingModifier<NavigationTitleKey>> {
        preference(key: NavigationTitleKey.self, value: String(title))
    }

    /// Configures the view's title for purposes of navigation (`SwiftUI.View.navigationTitle`).
    public func navigationTitle(_ title: Text) -> ModifiedContent<Self, _PreferenceWritingModifier<NavigationTitleKey>> {
        preference(key: NavigationTitleKey.self, value: title.storage.description)
    }
}
