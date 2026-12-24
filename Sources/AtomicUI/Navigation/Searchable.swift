@_spi(Host) import AtomicCore

// MARK: - Environment

private struct ToolbarCompactSearchKey: EnvironmentKey { static let defaultValue = false }
private struct SearchDismissKey: EnvironmentKey { static var defaultValue: DismissSearchAction { DismissSearchAction() } }
private struct IsSearchingKey: EnvironmentKey { static let defaultValue = false }
private struct SearchSettingsKey: EnvironmentKey { static var defaultValue: SearchSettings { SearchSettings() } }
private struct SidebarSearchKey: EnvironmentKey { static var defaultValue: AnyView? { nil } }
private struct SearchSuggestionsPlacementKey: EnvironmentKey { static let defaultValue = SearchSuggestionsPlacement.automatic }

/// What the modifiers around a searchable view say of its field.
struct SearchSettings {
    var suggestions: AnyView?
    var hiddenSuggestions: SearchSuggestionsPlacement.Set = []
    var scopes: AnyView?
    var activation = SearchScopeActivation.automatic
    var focus: (get: () -> Bool, set: (Bool) -> Void)?
}

private struct SearchedTextKey: EnvironmentKey { static let defaultValue = "" }

extension EnvironmentValues {
    /// True when the hosting window's titlebar is too narrow for an expanded search field, which collapses to a
    /// magnifying glass button until clicked.
    var _toolbarCompactSearch: Bool {
        get { self[ToolbarCompactSearchKey.self] }
        set { self[ToolbarCompactSearchKey.self] = newValue }
    }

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

    /// Where the suggestions of a search are shown (`SwiftUI.EnvironmentValues.searchSuggestionsPlacement`).
    public internal(set) var searchSuggestionsPlacement: SearchSuggestionsPlacement {
        get { self[SearchSuggestionsPlacementKey.self] }
        set { self[SearchSuggestionsPlacementKey.self] = newValue }
    }

    /// What is written in the search field of the views around.
    var _searchedText: String {
        get { self[SearchedTextKey.self] }
        set { self[SearchedTextKey.self] = newValue }
    }

    var _searchSettings: SearchSettings {
        get { self[SearchSettingsKey.self] }
        set { self[SearchSettingsKey.self] = newValue }
    }

    /// The search field that the sidebar of a split view shows over its content.
    var _sidebarSearch: AnyView? {
        get { self[SidebarSearchKey.self] }
        set { self[SidebarSearchKey.self] = newValue }
    }
}

// MARK: - Tokens

/// The tokens before the text of a search field.
struct SearchTokens {
    let views: AnyView
    let isEmpty: Bool
    let add: (Any) -> Void
    let removeLast: () -> Void
    let removeAll: () -> Void
    /// The ones it suggests, which are added when they are chosen.
    var suggested: AnyView?

    init<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        _ tokens: Binding<C>, @ViewBuilder token: @escaping (C.Element) -> T
    ) where C.Element: Identifiable {
        views = AnyView(ForEach(tokens.wrappedValue) { SearchToken(content: token($0)) })
        isEmpty = tokens.wrappedValue.isEmpty
        add = { new in
            guard let new = new as? C.Element, !tokens.wrappedValue.contains(where: { $0.id == new.id }) else { return }
            tokens.wrappedValue.append(new)
        }
        removeLast = {
            guard !tokens.wrappedValue.isEmpty else { return }
            tokens.wrappedValue.remove(at: tokens.wrappedValue.index(tokens.wrappedValue.endIndex, offsetBy: -1))
        }
        removeAll = { if !tokens.wrappedValue.isEmpty { tokens.wrappedValue.removeAll() } }
    }

    init<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        _ tokens: Binding<C>, suggested: Binding<C>, @ViewBuilder token: @escaping (C.Element) -> T
    ) where C.Element: Identifiable {
        self.init(tokens, token: token)
        let chosen = Set(tokens.wrappedValue.map(\.id))
        let left = suggested.wrappedValue.filter { !chosen.contains($0.id) }
        self.suggested = left.isEmpty ? nil : AnyView(ForEach(left) { token($0).searchCompletion($0) })
    }

    /// Tokens whose views may change them.
    init<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        editable tokens: Binding<C>, @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) where C.Element: Identifiable {
        self.init(tokens) { element in
            token(Binding(get: { tokens.wrappedValue.first { $0.id == element.id } ?? element }, set: { new in
                guard let index = tokens.wrappedValue.firstIndex(where: { $0.id == element.id }) else { return }
                tokens.wrappedValue.replaceSubrange(index...index, with: CollectionOfOne(new))
            }))
        }
    }
}

private struct SearchToken<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: Content

    var body: some View {
        content
            .font(.system(size: 11))
            .lineLimit(1)
            .padding(.horizontal, 5)
            .padding(.vertical, 1)
            .background(RoundedRectangle(cornerRadius: 4).fill(Color.accentColor.opacity(0.25)))
            .fixedSize()
    }
}

// MARK: - The field

/// The field that `.searchable` shows: a unified macOS search bezel with leading magnifier, tokens, plain text field,
/// and trailing clear button when there is something in it. In a toolbar it collapses to a magnifying glass button
/// when the window is narrow.
struct _SearchField: _RemoveGlobalActorIsolation, View {
    let text: Binding<String>
    let prompt: Text
    var tokens: SearchTokens?
    var suggestions: AnyView?
    var isInSidebar = false
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._toolbarCompactSearch) private var isToolbarCompact
    @State private var isExpanded = false

    var body: some View {
        let dark = colorScheme == .dark
        let fill = Color(white: dark ? 1 : 0, opacity: dark ? 0.08 : 0.05)
        let border = Color(white: dark ? 1 : 0, opacity: dark ? 0.16 : 0.14)
        let iconColor = Color(white: dark ? 1 : 0, opacity: dark ? 0.55 : 0.48)
        let text = text, tokens = tokens
        let expanded = $isExpanded
        let isCompact = isToolbarCompact && !isInSidebar
        let isEmpty = text.wrappedValue.isEmpty && tokens?.isEmpty != false
        if isCompact && !isExpanded && isEmpty {
            Button {
                expanded.wrappedValue = true
            } label: {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(iconColor)
                    .frame(width: 28, height: 24)
                    .background(RoundedRectangle(cornerRadius: 6).fill(fill))
                    .overlay(RoundedRectangle(cornerRadius: 6).stroke(border, lineWidth: 1))
            }
            .buttonStyle(.plain)
        } else {
            let field = HStack(spacing: 5) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(iconColor)
                    .accessibilityHidden(true)
                if let tokens, !tokens.isEmpty { HStack(spacing: 3) { tokens.views } }
                TextField(text: text, prompt: tokens?.isEmpty == false ? Text(verbatim: "") : prompt) { EmptyView() }
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity)
                    // What it suggests is under all of it.
                    .environment(\._textSuggestions, nil)
                    .accessibilityAddTraits(.isSearchField)
                if !isEmpty || isCompact {
                    Button {
                        text.wrappedValue = ""
                        tokens?.removeAll()
                        expanded.wrappedValue = false
                    } label: {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 11))
                            .foregroundColor(iconColor)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 7)
            .frame(width: isInSidebar ? nil : isCompact ? 150 : 196, height: 24)
            .frame(maxWidth: isInSidebar ? .infinity : nil)
            .background(RoundedRectangle(cornerRadius: 6).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(border, lineWidth: 1))
            ._onKeyInput { input in
                // Going back from the start of the text takes the last token.
                guard let tokens, !tokens.isEmpty, text.wrappedValue.isEmpty, input.phase != .up,
                      KeyEquivalent(input.key) == .delete else { return false }
                tokens.removeLast()
                return true
            }
            if let suggestions {
                field.modifier(_Suggesting(suggestions: suggestions, text: text, add: { tokens?.add($0) }))
            } else {
                field
            }
        }
    }
}

/// Gives a view a search field, and tells the views inside of the search.
struct Searchable: _RemoveGlobalActorIsolation, ViewModifier {
    let text: Binding<String>
    let isPresented: Binding<Bool>?
    let placement: SearchFieldPlacement
    let prompt: Text
    let tokens: SearchTokens?
    @Environment(\._searchSettings) private var settings
    @Environment(\._isInSidebar) private var isInSidebar
    @Environment(\.self) private var environment
    @State private var isFocused = false

    /// What is under the field while a person types: the tokens it may take, then the suggestions of the view.
    private var suggestions: AnyView? {
        guard !settings.hiddenSuggestions.contains(.menu), tokens?.suggested != nil || settings.suggestions != nil else { return nil }
        return AnyView(Group {
            tokens?.suggested
            settings.suggestions
        }.environment(\.searchSuggestionsPlacement, .menu))
    }

    func body(content: Content) -> some View {
        let focused = $isFocused, text = text, presented = isPresented, tokens = tokens, settings = settings
        nonisolated(unsafe) let dismiss = {
            text.wrappedValue = ""
            tokens?.removeAll()
            focused.wrappedValue = false
            presented?.wrappedValue = false
        }
        let isInOwnSidebar = placement == .sidebar && isInSidebar
        let field = _SearchField(text: text, prompt: prompt, tokens: tokens, suggestions: suggestions,
                                 isInSidebar: placement == .sidebar)
            ._submitsSearch()
            ._focusRequest(get: { presented?.wrappedValue ?? settings.focus?.get() ?? focused.wrappedValue }, set: {
                focused.wrappedValue = $0
                if presented?.wrappedValue != $0 { presented?.wrappedValue = $0 }
                settings.focus?.set($0)
            })
            .controlSize(.small)
            ._copyingSubmit(from: environment)
        let isSearching = isFocused || !text.wrappedValue.isEmpty || tokens?.isEmpty == false
        let showsScopes = switch settings.activation {
        case .onTextEntry: !text.wrappedValue.isEmpty || tokens?.isEmpty == false
        case .onSearchPresentation: isFocused || presented?.wrappedValue == true
        default: isSearching
        }
        var entries: [_ToolbarEntry] = []
        if placement != .sidebar {
            var entry = _ToolbarEntry(placement: .primaryAction, view: AnyView(field))
            entry.isSearch = true
            entries = [entry]
        }
        return VStack(spacing: 0) {
            if isInOwnSidebar { field.modifier(_InSidebar()) }
            if let scopes = settings.scopes, showsScopes { scopes.padding(6) }
            content
        }
        .environment(\.isSearching, isSearching)
        .environment(\._searchedText, text.wrappedValue)
        .environment(\.dismissSearch, DismissSearchAction { dismiss() })
        // What was said is of this field only.
        .environment(\._searchSettings, SearchSettings())
        .transformEnvironment(\._sidebarSearch) { if placement == .sidebar, !isInOwnSidebar { $0 = AnyView(field) } }
        .transformPreference(ToolbarItemsKey.self) { [entries] in $0 += entries }
    }

    /// Where a search field is in a sidebar.
    struct _InSidebar: _RemoveGlobalActorIsolation, ViewModifier {
        func body(content: Content) -> some View { content.padding(.horizontal, 10).padding(.top, 4).padding(.bottom, 8) }
    }
}

// MARK: - Modifiers

nonisolated extension View {
    /// Shows `suggestions` under the search field of this view while it has the keyboard
    /// (`SwiftUI.View.searchSuggestions(_:)`).
    nonisolated public func searchSuggestions<S: View>(@ViewBuilder _ suggestions: () -> S) -> some View {
        let suggestions = AnyView(suggestions())
        return transformEnvironment(\._searchSettings) { $0.suggestions = suggestions }
    }

    /// Shows or hides the suggestions of a search in the places given. A Mac shows them under the field
    /// (`SwiftUI.View.searchSuggestions(_:for:)`).
    nonisolated public func searchSuggestions(
        _ visibility: Visibility, for placements: SearchSuggestionsPlacement.Set
    ) -> some View {
        transformEnvironment(\._searchSettings) {
            if visibility == .hidden { $0.hiddenSuggestions.formUnion(placements) } else { $0.hiddenSuggestions.subtract(placements) }
        }
    }

    /// Writes `completion` in the search field when this suggestion is chosen
    /// (`SwiftUI.View.searchCompletion(_:)`).
    nonisolated public func searchCompletion(_ completion: String) -> some View {
        containerValue(\._completion, .text(completion))
    }

    /// Adds `token` to those of the search field when this suggestion is chosen
    /// (`SwiftUI.View.searchCompletion(_:)`).
    nonisolated public func searchCompletion<T: Identifiable>(_ token: T) -> some View {
        containerValue(\._completion, .token(token))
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
            settings.activation = activation
        }
    }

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
