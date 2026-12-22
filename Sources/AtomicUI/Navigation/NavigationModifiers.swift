import Foundation
@_spi(Host) import AtomicCore

// MARK: - Window titles

struct NavigationSubtitleKey: PreferenceKey {
    static let defaultValue = ""

    static func reduce(value: inout String, nextValue: () -> String) {
        let next = nextValue()
        if !next.isEmpty { value = next }
    }
}

/// The file a window shows, whose icon goes beside its title.
struct NavigationDocumentKey: PreferenceKey {
    static let defaultValue: URL? = nil

    static func reduce(value: inout URL?, nextValue: () -> URL?) { value = nextValue() ?? value }
}

/// What the views of a window ask of its toolbar.
struct ToolbarSettings: Equatable {
    var isHidden = false
    var hidesBackground = false
    var hidesTitle = false
}

struct ToolbarSettingsKey: PreferenceKey {
    static let defaultValue = ToolbarSettings()

    static func reduce(value: inout ToolbarSettings, nextValue: () -> ToolbarSettings) {
        let next = nextValue()
        value.isHidden = value.isHidden || next.isHidden
        value.hidesBackground = value.hidesBackground || next.hidesBackground
        value.hidesTitle = value.hidesTitle || next.hidesTitle
    }
}

extension View {
    /// Names the window with a text the user can change (`SwiftUI.View.navigationTitle(_:)`).
    public func navigationTitle(_ title: Binding<String>) -> some View { navigationTitle(title.wrappedValue) }

    /// Sets the second line of the title of the window (`SwiftUI.View.navigationSubtitle(_:)`).
    nonisolated public func navigationSubtitle(_ subtitle: Text) -> some View {
        preference(key: NavigationSubtitleKey.self, value: subtitle.rawString)
    }

    /// (`SwiftUI.View.navigationSubtitle(_:)`)
    nonisolated public func navigationSubtitle(_ subtitleKey: LocalizedStringKey) -> some View {
        navigationSubtitle(Text(subtitleKey))
    }

    /// (`SwiftUI.View.navigationSubtitle(_:)`)
    @_disfavoredOverload
    nonisolated public func navigationSubtitle<S: StringProtocol>(_ subtitle: S) -> some View {
        navigationSubtitle(Text(verbatim: String(subtitle)))
    }

    /// Says which file the window shows, for the icon beside its title (`SwiftUI.View.navigationDocument(_:)`).
    nonisolated public func navigationDocument(_ url: URL) -> some View {
        preference(key: NavigationDocumentKey.self, value: url)
    }

    /// Shows `destination` over the pages of the stack while `isPresented` is true
    /// (`SwiftUI.View.navigationDestination(isPresented:destination:)`).
    public func navigationDestination<V: View>(
        isPresented: Binding<Bool>, @ViewBuilder destination: () -> V
    ) -> some View {
        modifier(PresentedDestination(isPresented: isPresented, page: AnyView(destination())))
    }

    /// Shows the destination of the item of a binding, while there is one
    /// (`SwiftUI.View.navigationDestination(item:destination:)`).
    public func navigationDestination<D: Hashable, C: View>(
        item: Binding<D?>, @ViewBuilder destination: @escaping (D) -> C
    ) -> some View {
        modifier(PresentedDestination(
            isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } }),
            page: item.wrappedValue.map { AnyView(destination($0)) }))
    }

    /// Hides the button that goes back to the page before (`SwiftUI.View.navigationBarBackButtonHidden(_:)`).
    nonisolated public func navigationBarBackButtonHidden(_ hidesBackButton: Bool = true) -> some View {
        preference(key: BackButtonHiddenKey.self, value: hidesBackButton)
    }

    /// (`SwiftUI.View.navigationTransition(_:)`; pages are changed without a transition, as on a Mac)
    nonisolated public func navigationTransition(_ style: some NavigationTransition) -> some View { self }
}

struct BackButtonHiddenKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private struct PresentedDestination: ViewModifier, _AppliedOnce {
    @Binding var isPresented: Bool
    let page: AnyView?
    @Environment(\.navigator) private var navigator: Navigator?
    @State private var identifier = UUID()

    func body(content: Content) -> some View {
        let binding = $isPresented, id = identifier, navigator = navigator
        if isPresented, let page { navigator?.presented[id] = page }
        return content.onChange(of: isPresented, initial: true) { _, shown in
            if shown {
                navigator?.present(id) { binding.wrappedValue = false }
            } else {
                navigator?.withdraw(id)
            }
        }
    }
}

// MARK: - Toolbars

extension View {
    nonisolated private func toolbarSettings(_ change: @escaping (inout ToolbarSettings) -> Void) -> some View {
        transformPreference(ToolbarSettingsKey.self, change)
    }

    /// Shows or hides the toolbar of the window (`SwiftUI.View.toolbarVisibility(_:for:)`).
    nonisolated public func toolbarVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings { $0.isHidden = visibility == .hidden }
    }

    /// (`SwiftUI.View.toolbar(_:for:)`)
    nonisolated public func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings { $0.isHidden = visibility == .hidden }
    }

    /// Shows or hides the background of the toolbar of the window
    /// (`SwiftUI.View.toolbarBackgroundVisibility(_:for:)`).
    nonisolated public func toolbarBackgroundVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings { $0.hidesBackground = visibility == .hidden }
    }

    /// (`SwiftUI.View.toolbarBackground(_:for:)`)
    nonisolated public func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings { $0.hidesBackground = visibility == .hidden }
    }

    /// Takes something the system puts in the toolbar out of it (`SwiftUI.View.toolbar(removing:)`).
    nonisolated public func toolbar(removing defaultItemKind: ToolbarDefaultItemKind?) -> some View {
        toolbarSettings { $0.hidesTitle = defaultItemKind == .title }
    }

    /// Sets what the toolbar is for; a window of a Mac shows all of them alike (`SwiftUI.View.toolbarRole(_:)`).
    nonisolated public func toolbarRole(_ role: ToolbarRole) -> some View { self }

    /// Sets how large the title is on a phone (`SwiftUI.View.toolbarTitleDisplayMode(_:)`).
    nonisolated public func toolbarTitleDisplayMode(_ mode: ToolbarTitleDisplayMode) -> some View { self }

    /// Puts the items of `content` in the toolbar (`SwiftUI.View.toolbar(id:content:)`). They cannot be rearranged.
    public func toolbar<Content: View>(id: String, @ViewBuilder content: () -> Content) -> some View {
        toolbar(content: content)
    }
}

// MARK: - Searching

private struct SearchDismissKey: EnvironmentKey { static var defaultValue: DismissSearchAction { DismissSearchAction() } }
private struct IsSearchingKey: EnvironmentKey { static let defaultValue = false }

struct SearchSettings {
    var suggestions: AnyView?
    var scopes: AnyView?
    var tokens: AnyView?
    var focus: (get: () -> Bool, set: (Bool) -> Void)?
}

private struct SearchSettingsKey: EnvironmentKey { static var defaultValue: SearchSettings { SearchSettings() } }

extension EnvironmentValues {
    /// Whether the search field of the view around has the keyboard or a text (`SwiftUI.EnvironmentValues.isSearching`).
    public var isSearching: Bool {
        get { self[IsSearchingKey.self] }
        set { self[IsSearchingKey.self] = newValue }
    }

    /// Ends the search of the view around (`SwiftUI.EnvironmentValues.dismissSearch`).
    public var dismissSearch: DismissSearchAction {
        get { self[SearchDismissKey.self] }
        set { self[SearchDismissKey.self] = newValue }
    }

    var _searchSettings: SearchSettings {
        get { self[SearchSettingsKey.self] }
        set { self[SearchSettingsKey.self] = newValue }
    }
}

struct Searchable: ViewModifier {
    let text: Binding<String>
    let isPresented: Binding<Bool>?
    let prompt: Text
    let tokens: AnyView?
    @Environment(\._searchSettings) private var settings
    @Environment(\.self) private var environment
    @State private var isFocused = false

    func body(content: Content) -> some View {
        let focused = $isFocused, text = text, presented = isPresented
        nonisolated(unsafe) let dismiss = {
            text.wrappedValue = ""
            focused.wrappedValue = false
            presented?.wrappedValue = false
        }
        var settings = settings
        settings.tokens = tokens
        let field = _ToolbarSearchField(text: text, prompt: prompt)
            ._submitsSearch()
            ._focusRequest(get: { presented?.wrappedValue ?? focused.wrappedValue }, set: {
                focused.wrappedValue = $0
                if presented?.wrappedValue != $0 { presented?.wrappedValue = $0 }
                settings.focus?.set($0)
            })
            .environment(\._searchSettings, settings)
            .controlSize(.small)
        let entry = _ToolbarEntry(placement: .primaryAction, view: AnyView(field._copyingSubmit(from: environment)))
        return VStack(spacing: 0) {
            if let scopes = settings.scopes, isFocused || !text.wrappedValue.isEmpty {
                scopes.padding(6)
            }
            content
        }
        .environment(\.isSearching, isFocused || !text.wrappedValue.isEmpty)
        .environment(\.dismissSearch, DismissSearchAction { dismiss() })
        .transformPreference(ToolbarItemsKey.self) { $0.append(entry) }
    }
}

extension View {
    /// Shows a search field for `text` in the toolbar, which has the keyboard while `isPresented` is true
    /// (`SwiftUI.View.searchable(text:isPresented:placement:prompt:)`).
    nonisolated public func searchable(
        text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil
    ) -> some View {
        modifier(Searchable(text: text, isPresented: isPresented, prompt: prompt ?? Text("Search"), tokens: nil))
    }

    /// (`SwiftUI.View.searchable(text:isPresented:placement:prompt:)`)
    nonisolated public func searchable(
        text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey
    ) -> some View {
        searchable(text: text, isPresented: isPresented, placement: placement, prompt: Text(prompt))
    }

    /// (`SwiftUI.View.searchable(text:tokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        let shown = HStack(spacing: 3) {
            ForEach(tokens.wrappedValue) { element in
                token(element).font(.system(size: 11)).padding(.horizontal, 5).padding(.vertical, 1)
                    .background(Capsule().fill(Color.accentColor.opacity(0.25)))
            }
        }
        return modifier(Searchable(text: text, isPresented: nil, prompt: prompt ?? Text("Search"), tokens: AnyView(shown)))
    }

    /// Shows `suggestions` under the search field of this view while it has the keyboard
    /// (`SwiftUI.View.searchSuggestions(_:)`).
    nonisolated public func searchSuggestions<S: View>(@ViewBuilder _ suggestions: () -> S) -> some View {
        let suggestions = AnyView(suggestions())
        return transformEnvironment(\._searchSettings) { $0.suggestions = suggestions }
    }

    /// Lets the user choose where to search (`SwiftUI.View.searchScopes(_:scopes:)`).
    nonisolated public func searchScopes<V: Hashable, S: View>(
        _ scope: Binding<V>, @ViewBuilder scopes: () -> S
    ) -> some View {
        searchScopes(scope, activation: .automatic, scopes)
    }

    /// (`SwiftUI.View.searchScopes(_:activation:_:)`)
    nonisolated public func searchScopes<V: Hashable, S: View>(
        _ scope: Binding<V>, activation: SearchScopeActivation, @ViewBuilder _ scopes: () -> S
    ) -> some View {
        let content = scopes()
        return transformEnvironment(\._searchSettings) { settings in
            settings.scopes = AnyView(
                Picker("Scope", selection: scope) { content }.pickerStyle(.segmented).labelsHidden().fixedSize())
        }
    }

    /// Writes `completion` in the search field when this suggestion is chosen
    /// (`SwiftUI.View.searchCompletion(_:)`).
    public func searchCompletion(_ completion: String) -> some View { modifier(SearchCompletion(text: completion)) }

    /// Ties the keyboard of the search field to some state, both ways (`SwiftUI.View.searchFocused(_:)`).
    nonisolated public func searchFocused(_ binding: FocusState<Bool>.Binding) -> some View {
        transformEnvironment(\._searchSettings) {
            $0.focus = (get: { binding.wrappedValue }, set: { binding.wrappedValue = $0 })
        }
    }

    /// (`SwiftUI.View.searchFocused(_:equals:)`)
    nonisolated public func searchFocused<V: Hashable>(_ binding: FocusState<V>.Binding, equals value: V) -> some View {
        transformEnvironment(\._searchSettings) {
            $0.focus = (get: { binding.wrappedValue == value }, set: { if $0 { binding.wrappedValue = value } })
        }
    }

    /// (`SwiftUI.View.searchPresentationToolbarBehavior(_:)`)
    nonisolated public func searchPresentationToolbarBehavior(_ behavior: SearchPresentationToolbarBehavior) -> some View { self }
}

private struct SearchTextKey: EnvironmentKey { static var defaultValue: Binding<String>? { nil } }

extension EnvironmentValues {
    var _searchText: Binding<String>? {
        get { self[SearchTextKey.self] }
        set { self[SearchTextKey.self] = newValue }
    }
}

private struct SearchCompletion: ViewModifier {
    let text: String
    @Environment(\._searchText) private var field

    func body(content: Content) -> some View {
        let field = field
        return Button { field?.wrappedValue = text } label: { content.frame(maxWidth: .infinity, alignment: .leading) }
            .buttonStyle(.plain)
    }
}
