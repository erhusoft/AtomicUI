import AtomicCore

private struct ToolbarCompactSearchKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// True when the hosting window's titlebar is too narrow for an expanded search field,
    /// so `_ToolbarSearchField` collapses to a magnifying glass button until clicked.
    var _toolbarCompactSearch: Bool {
        get { self[ToolbarCompactSearchKey.self] }
        set { self[ToolbarCompactSearchKey.self] = newValue }
    }
}

/// The search field that `.searchable` asks the window's toolbar to show: a unified macOS search bezel
/// with leading magnifier, plain text field, and trailing clear button when non-empty.
/// Collapses to a magnifying glass button when the window is narrow.
struct _ToolbarSearchField: View {
    let text: Binding<String>
    let prompt: Text
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\._toolbarCompactSearch) private var isCompact
    @State private var isExpanded = false

    var body: some View {
        let dark = colorScheme == .dark
        let fill = Color(white: dark ? 1 : 0, opacity: dark ? 0.08 : 0.05)
        let border = Color(white: dark ? 1 : 0, opacity: dark ? 0.16 : 0.14)
        let iconColor = Color(white: dark ? 1 : 0, opacity: dark ? 0.55 : 0.48)
        let text = text
        let expanded = $isExpanded
        let collapsed = isCompact && !isExpanded && text.wrappedValue.isEmpty
        if collapsed {
            return AnyView(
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
            )
        }
        return AnyView(
            HStack(spacing: 5) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(iconColor)
                TextField(text: text, prompt: prompt) { EmptyView() }
                    .textFieldStyle(.plain)
                    .font(.system(size: 12))
                    .frame(maxWidth: .infinity)
                if !text.wrappedValue.isEmpty || isCompact {
                    Button {
                        text.wrappedValue = ""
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
            .frame(width: isCompact ? 150 : 196, height: 24)
            .background(RoundedRectangle(cornerRadius: 6).fill(fill))
            .overlay(RoundedRectangle(cornerRadius: 6).stroke(border, lineWidth: 1))
        )
    }
}

extension View {
    /// Shows a search field that edits `text` at the trailing end of the window's toolbar, as macOS places it
    /// (`SwiftUI.View.searchable(text:placement:prompt:)`). The view filters its content by `text` itself.
    public func searchable(text: Binding<String>, placement: SearchFieldPlacement = SearchFieldPlacement(),
                           prompt: Text? = nil) -> some View {
        let entry = _ToolbarEntry(placement: .primaryAction, view: AnyView(
            _ToolbarSearchField(text: text, prompt: prompt ?? Text("Search")).controlSize(.small)))
        return transformPreference(ToolbarItemsKey.self) { $0.append(entry) }
    }

    /// Shows a search field that edits `text`, with `prompt` while it is empty.
    public func searchable<S: StringProtocol>(text: Binding<String>, placement: SearchFieldPlacement = SearchFieldPlacement(),
                                              prompt: S) -> some View {
        searchable(text: text, placement: placement, prompt: Text(String(prompt)))
    }
}
