@_spi(Host) import AtomicCore
import Foundation

// The forms of `searchable`: with a prompt of each kind, tokens or none, and a binding to whether it is presented.

nonisolated extension View {
    nonisolated private func search(
        _ text: Binding<String>, _ isPresented: Binding<Bool>?, _ placement: SearchFieldPlacement, _ prompt: Text?,
        _ tokens: SearchTokens? = nil
    ) -> some View {
        modifier(Searchable(text: text, isPresented: isPresented, placement: placement, prompt: prompt ?? Text("Search"),
                            tokens: tokens))
    }

    // MARK: Text

    /// Shows a search field for `text` in the toolbar of the window, or where `placement` says. The view filters its
    /// content itself
    /// (`SwiftUI.View.searchable(text:placement:prompt:)`)
    nonisolated public func searchable(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil
    ) -> some View {
        search(text, nil, placement, prompt)
    }

    /// (`SwiftUI.View.searchable(text:placement:prompt:)`)
    nonisolated public func searchable(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey
    ) -> some View {
        search(text, nil, placement, Text(prompt))
    }

    /// (`SwiftUI.View.searchable(text:placement:prompt:)`)
    nonisolated public func searchable<S: StringProtocol>(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic,
        prompt: S
    ) -> some View {
        search(text, nil, placement, Text(String(prompt)))
    }

    /// (`SwiftUI.View.searchable(text:placement:prompt:)`)
    @_disfavoredOverload
    nonisolated public func searchable(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource
    ) -> some View {
        search(text, nil, placement, Text(prompt))
    }

    /// (`SwiftUI.View.searchable(text:isPresented:placement:prompt:)`)
    nonisolated public func searchable(
        text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil
    ) -> some View {
        search(text, isPresented, placement, prompt)
    }

    /// (`SwiftUI.View.searchable(text:isPresented:placement:prompt:)`)
    nonisolated public func searchable(
        text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey
    ) -> some View {
        search(text, isPresented, placement, Text(prompt))
    }

    /// (`SwiftUI.View.searchable(text:isPresented:placement:prompt:)`)
    nonisolated public func searchable<S: StringProtocol>(
        text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: S
    ) -> some View {
        search(text, isPresented, placement, Text(String(prompt)))
    }

    /// (`SwiftUI.View.searchable(text:isPresented:placement:prompt:)`)
    @_disfavoredOverload
    nonisolated public func searchable(
        text: Binding<String>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource
    ) -> some View {
        search(text, isPresented, placement, Text(prompt))
    }

    // MARK: Tokens

    /// Shows a search field with `tokens` before its text
    /// (`SwiftUI.View.searchable(text:tokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, prompt, SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(prompt), SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, S: StringProtocol>(
        text: Binding<String>, tokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: S,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(String(prompt)), SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:placement:prompt:token:)`)
    @_disfavoredOverload
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(prompt), SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, prompt, SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(prompt), SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, S: StringProtocol>(
        text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: S,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(String(prompt)), SearchTokens(tokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:isPresented:placement:prompt:token:)`)
    @_disfavoredOverload
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(prompt), SearchTokens(tokens, token: token))
    }

    // MARK: Tokens that can be changed

    /// Shows a search field with tokens whose views may change them
    /// (`SwiftUI.View.searchable(text:editableTokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, prompt, SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(prompt), SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, S: StringProtocol>(
        text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: S,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(String(prompt)), SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:placement:prompt:token:)`)
    @_disfavoredOverload
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, editableTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(prompt), SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, prompt, SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(prompt), SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, S: StringProtocol>(
        text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: S,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(String(prompt)), SearchTokens(editable: editableTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:editableTokens:isPresented:placement:prompt:token:)`)
    @_disfavoredOverload
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, editableTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource,
        @ViewBuilder token: @escaping (Binding<C.Element>) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(prompt), SearchTokens(editable: editableTokens, token: token))
    }

    // MARK: Suggested tokens

    /// Shows a search field that suggests tokens while a person types
    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, prompt, SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(prompt), SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, S: StringProtocol>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: S,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(String(prompt)), SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:placement:prompt:token:)`)
    @_disfavoredOverload
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, nil, placement, Text(prompt), SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: Text? = nil,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, prompt, SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringKey,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(prompt), SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:isPresented:placement:prompt:token:)`)
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View, S: StringProtocol>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: S,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(String(prompt)), SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    /// (`SwiftUI.View.searchable(text:tokens:suggestedTokens:isPresented:placement:prompt:token:)`)
    @_disfavoredOverload
    nonisolated public func searchable<C: RandomAccessCollection & RangeReplaceableCollection, T: View>(
        text: Binding<String>, tokens: Binding<C>, suggestedTokens: Binding<C>, isPresented: Binding<Bool>, placement: SearchFieldPlacement = .automatic,
        prompt: LocalizedStringResource,
        @ViewBuilder token: @escaping (C.Element) -> T
    ) -> some View where C.Element: Identifiable {
        search(text, isPresented, placement, Text(prompt), SearchTokens(tokens, suggested: suggestedTokens, token: token))
    }

    // MARK: Suggestions in the same call

    /// (`SwiftUI.View.searchable(text:placement:prompt:suggestions:)`)
    @available(*, deprecated, message: "Use the searchable modifier with the searchSuggestions modifier")
    nonisolated public func searchable<S: View>(
        text: Binding<String>, placement: SearchFieldPlacement = .automatic, prompt: Text? = nil, @ViewBuilder suggestions: () -> S
    ) -> some View {
        search(text, nil, placement, prompt).searchSuggestions(suggestions)
    }
}
