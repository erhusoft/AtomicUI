import AtomicCore

/// The search field that `.searchable` asks the window's toolbar to show: a magnifier and a text field.
struct _ToolbarSearchField: View {
    let text: Binding<String>
    let prompt: Text

    var body: some View {
        HStack(spacing: 4) {
            Image(systemName: "magnifyingglass")
            TextField(text: text, prompt: prompt) { EmptyView() }
        }
        .frame(width: 180)
    }
}

extension View {
    /// Shows a search field that edits `text` at the trailing end of the window's toolbar, as macOS places it
    /// (`SwiftUI.View.searchable(text:placement:prompt:)`). The view filters its content by `text` itself.
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = SearchFieldPlacement(),
                           prompt: Text? = nil) -> some View {
        preference(key: ToolbarItemsKey.self, value: [
            _ToolbarEntry(placement: .primaryAction, view: AnyView(
                _ToolbarSearchField(text: text, prompt: prompt ?? Text("Search")).controlSize(.small))),
        ])
    }

    /// Shows a search field that edits `text`, with `prompt` while it is empty.
    public func searchable<S: StringProtocol>(text: Binding<String>, placement: SearchFieldPlacement = SearchFieldPlacement(),
                                              prompt: S) -> some View {
        searchable(text: text, placement: placement, prompt: Text(String(prompt)))
    }
}
