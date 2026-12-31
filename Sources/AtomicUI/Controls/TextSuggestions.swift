@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
#endif

/// What choosing a suggestion gives the text input it is for.
enum _Completion {
    case text(String)
    /// An element of the tokens of a search field.
    case token(Any)
}

private struct CompletionKey: ContainerValueKey { static var defaultValue: _Completion? { nil } }

extension ContainerValues {
    var _completion: _Completion? {
        get { self[CompletionKey.self] }
        set { self[CompletionKey.self] = newValue }
    }
}

private struct TextSuggestionsKey: EnvironmentKey { static var defaultValue: AnyView? { nil } }

extension EnvironmentValues {
    /// What the text inputs suggest while a person types in them.
    var _textSuggestions: AnyView? {
        get { self[TextSuggestionsKey.self] }
        set { self[TextSuggestionsKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Shows `suggestions` under the text inputs of this view while they have the keyboard
    /// (`SwiftUI.View.textInputSuggestions(_:)`).
    nonisolated public func textInputSuggestions<S: View>(@ViewBuilder _ suggestions: () -> S) -> some View {
        environment(\._textSuggestions, AnyView(suggestions()))
    }

    /// Suggests a view for each element of `data` (`SwiftUI.View.textInputSuggestions(_:content:)`).
    nonisolated public func textInputSuggestions<Data: RandomAccessCollection, Content: View>(
        _ data: Data, @ViewBuilder content: @escaping (Data.Element) -> Content
    ) -> some View where Data.Element: Identifiable {
        textInputSuggestions { ForEach(data) { content($0) } }
    }

    /// (`SwiftUI.View.textInputSuggestions(_:id:content:)`)
    nonisolated public func textInputSuggestions<Data: RandomAccessCollection, ID: Hashable, Content: View>(
        _ data: Data, id: KeyPath<Data.Element, ID>, @ViewBuilder content: @escaping (Data.Element) -> Content
    ) -> some View {
        textInputSuggestions { ForEach(data, id: id) { content($0) } }
    }

    /// Writes `completion` in the text input when this suggestion is chosen (`SwiftUI.View.textInputCompletion(_:)`).
    nonisolated public func textInputCompletion(_ completion: String) -> some View {
        containerValue(\._completion, .text(completion))
    }
}

/// Shows the suggestions for a text input under it while it has the keyboard. The arrows go through them, Return
/// chooses one and Escape puts them away until something else is typed.
struct _Suggesting: _RemoveGlobalActorIsolation, ViewModifier {
    let suggestions: AnyView
    let text: Binding<String>
    /// Takes a chosen token.
    var add: (Any) -> Void = { _ in }

    /// What the rows shown are, for the keys.
    private final class Rows { var completions: [_Completion?] = [] }

    @State private var isEditing = false
    @State private var highlighted: Int?
    /// The text for which they were put away.
    @State private var dismissedText: String?
    @State private var rows = Rows()

    func body(content: Content) -> some View {
        let text = text, add = add, rows = rows
        let highlighted = $highlighted, dismissedText = $dismissedText, editing = $isEditing
        let isShown = isEditing && dismissedText.wrappedValue != text.wrappedValue
        let choose: (_Completion) -> Void = { completion in
            switch completion {
            case .text(let new): text.wrappedValue = new
            case .token(let token): add(token)
            }
            dismissedText.wrappedValue = text.wrappedValue
            highlighted.wrappedValue = nil
        }
        return content
            ._onKeyInput { input in
                guard isShown, input.phase != .up, input.modifiers.isEmpty else { return false }
                let choices = rows.completions.indices.filter { rows.completions[$0] != nil }
                switch KeyEquivalent(input.key) {
                case .downArrow, .upArrow:
                    guard !choices.isEmpty else { return false }
                    let place = highlighted.wrappedValue.flatMap { choices.firstIndex(of: $0) }
                    let isDown = KeyEquivalent(input.key) == .downArrow
                    let next = place.map { $0 + (isDown ? 1 : -1) } ?? (isDown ? 0 : choices.count - 1)
                    // Before the first one there is only the text.
                    highlighted.wrappedValue = next < 0 ? nil : choices[min(next, choices.count - 1)]
                    return true
                case .return:
                    guard let index = highlighted.wrappedValue, rows.completions.indices.contains(index),
                          let completion = rows.completions[index] else { return false }
                    choose(completion)
                    return true
                case .escape:
                    guard !rows.completions.isEmpty else { return false }
                    dismissedText.wrappedValue = text.wrappedValue
                    highlighted.wrappedValue = nil
                    return true
                default:
                    return false
                }
            }
            ._onFocusWithin {
                editing.wrappedValue = $0
                if !$0 { dismissedText.wrappedValue = nil }
            }
            .onChange(of: text.wrappedValue) { _, _ in highlighted.wrappedValue = nil }
            .modifier(_PanelUnderField(isPresented: isShown) {
                SuggestionRows(suggestions: suggestions, highlighted: highlighted, choose: choose) { rows.completions = $0 }
            })
    }
}

private struct SuggestionRows: _RemoveGlobalActorIsolation, View {
    let suggestions: AnyView
    let highlighted: Binding<Int?>
    let choose: (_Completion) -> Void
    let show: ([_Completion?]) -> Void

    var body: some View {
        let highlighted = highlighted, choose = choose
        Group(subviews: suggestions) { views in
            let _ = show(views.map(\.containerValues._completion))
            if !views.isEmpty {
                VStack(alignment: .leading, spacing: 0) {
                    ForEach(Array(views.enumerated()), id: \.element.id) { index, view in
                        let completion = view.containerValues._completion
                        let isChosen = highlighted.wrappedValue == index
                        view
                            .font(.system(size: 13))
                            .foregroundStyle(isChosen ? Color.white : Color.primary)
                            .padding(.horizontal, 8)
                            .frame(maxWidth: .infinity, minHeight: 22, alignment: .leading)
                            .background(RoundedRectangle(cornerRadius: 5).fill(isChosen ? Color.accentColor : .clear))
                            .contentShape(Rectangle())
                            .onHover { isOver in
                                guard completion != nil else { return }
                                if isOver { highlighted.wrappedValue = index } else if isChosen { highlighted.wrappedValue = nil }
                            }
                            .modifier(Chosen(action: completion.map { completion in { choose(completion) } }))
                    }
                }
                .padding(5)
            }
        }
    }

    private struct Chosen: _RemoveGlobalActorIsolation, ViewModifier {
        let action: (() -> Void)?

        @ViewBuilder func body(content: Content) -> some View {
            if let action { content._onPress(perform: action) } else { content }
        }
    }
}

// MARK: - The panel

/// Shows a panel under a field that leaves the keyboard to it.
private struct _PanelUnderField<Panel: View>: _RemoveGlobalActorIsolation, ViewModifier {
    let isPresented: Bool
    let panel: () -> Panel
    @Environment(\._systemPopoverHost) private var host
    @Environment(\.colorScheme) private var colorScheme
    @State private var window = _FieldPanel()

    private struct Placement: Equatable {
        let frame: LayoutRect
        let isPresented: Bool
        /// Goes up each time the field is evaluated, as what the panel shows may be other.
        let revision: Int
    }

    func body(content: Content) -> some View {
        let window = window, isPresented = isPresented, panel = panel, host = host, isDark = colorScheme == .dark
        window.revision += 1
        let revision = window.revision
        return content
            ._onGeometry(for: Placement.self) {
                Placement(frame: $0.frameInRoot, isPresented: isPresented, revision: revision)
            } action: { placement in
                nonisolated(unsafe) let content = AnyView(_PresentedPanel(content: panel))
                MainActor.assumeIsolated {
                    guard placement.isPresented, let view = host?.view else { return window.close() }
                    window.show(content, under: placement.frame, of: view, isDark: isDark)
                }
            }
            .onDisappear { MainActor.assumeIsolated { window.close() } }
    }
}

#if os(macOS)
/// A window like the one of a menu, for what a field suggests. It never takes the keyboard.
final class _FieldPanel: @unchecked Sendable {
    @MainActor private final class Window: AppKit.NSPanel {
        override var canBecomeKey: Bool { false }
        override var canBecomeMain: Bool { false }
    }

    var revision = 0
    @MainActor private var window: Window?
    @MainActor private(set) var hosting: NSHostingView<AnyView>?

    /// Whether it is on screen.
    @MainActor var isShown: Bool { window?.isVisible == true }

    @MainActor func show(_ content: AnyView, under frame: LayoutRect, of view: AppKit.NSView, isDark: Bool) {
        guard let parent = view.window else { return close() }
        let hosting = hosting ?? NSHostingView(unsized: content)
        hosting.rootView = content
        hosting.answersFirstMouse = true
        hosting.controlActivationWindow = parent
        self.hosting = hosting
        let size = hosting._fittingSize(.unspecified)
        // There is nothing to suggest.
        guard size.height > 0 else { return close() }
        let window = window ?? makeWindow(hosting)
        window.appearance = AppKit.NSAppearance(named: isDark ? .darkAqua : .aqua)
        let y = view.isFlipped ? frame.minY : view.bounds.maxY - frame.maxY
        let field = parent.convertToScreen(view.convert(
            AppKit.NSRect(x: frame.minX, y: y, width: frame.width, height: frame.height), to: nil))
        let screen = (parent.screen ?? AppKit.NSScreen.main)?.visibleFrame ?? field
        let width = min(max(field.width, size.width), screen.width), height = min(size.height, screen.height / 2)
        let gap = 4.0
        let below = field.minY - gap - height
        window.setFrame(AppKit.NSRect(x: min(field.minX, screen.maxX - width),
                                      y: below >= screen.minY ? below : field.maxY + gap, width: width, height: height),
                        display: true)
        if window.parent !== parent {
            window.parent?.removeChildWindow(window)
            parent.addChildWindow(window, ordered: .above)
        }
    }

    @MainActor func close() {
        guard let window, window.isVisible else { return }
        window.parent?.removeChildWindow(window)
        window.orderOut(nil)
    }

    @MainActor private func makeWindow(_ hosting: AppKit.NSView) -> Window {
        let window = Window(contentRect: .zero, styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: true)
        window.isReleasedWhenClosed = false
        window.isOpaque = false
        window.backgroundColor = .clear
        window.hasShadow = true
        window.level = .popUpMenu
        let material = AppKit.NSVisualEffectView()
        material.material = .menu
        material.state = .active
        material.wantsLayer = true
        material.layer?.cornerRadius = 8
        material.layer?.masksToBounds = true
        hosting.frame = material.bounds
        hosting.autoresizingMask = [.width, .height]
        material.addSubview(hosting)
        window.contentView = material
        self.window = window
        return window
    }

}
#elseif os(Windows)
import AtomicKit

/// A non-activating popup panel under a text field on Windows. Never steals keyboard focus from the field.
final class _FieldPanel: @unchecked Sendable {
    var revision = 0
    @MainActor private var window: AtomicKit.NSPanel?
    @MainActor private(set) var hosting: NSHostingView<AnyView>?

    @MainActor var isShown: Bool { window?.isVisible == true }

    @MainActor func show(_ content: AnyView, under frame: LayoutRect, of view: AtomicKit.NSView, isDark: Bool) {
        guard let parent = view.window else { return close() }
        let hosting = hosting ?? NSHostingView(unsized: content)
        hosting.rootView = content
        self.hosting = hosting
        let size = hosting._fittingSize(.unspecified)
        guard size.height > 0 else { return close() }
        let panel = window ?? AtomicKit.NSPanel(contentRect: NSRect(x: 0, y: 0, width: max(1, size.width), height: max(1, size.height)),
                                                styleMask: [.borderless, .nonactivatingPanel], backing: .buffered, defer: false)
        if panel.contentView !== hosting { panel.contentView = hosting }
        panel.appearance = NSAppearance(named: isDark ? .darkAqua : .aqua)
        self.window = panel

        let field = parent.convertToScreen(NSRect(x: view.frame.origin.x + frame.minX, y: view.frame.origin.y + frame.minY,
                                                  width: frame.width, height: frame.height))
        // The screen of Windows goes down from the top, as the window does.
        let work = parent.screen?.visibleFrame ?? field
        let width = min(max(field.width, size.width), work.width).rounded(.up)
        let height = min(size.height, work.height / 2).rounded(.up)
        let gap = 4.0
        let below = field.maxY + gap
        let y = (below + height <= work.maxY) ? below : max(work.minY, field.minY - gap - height)
        let x = min(max(field.minX, work.minX), max(work.minX, work.maxX - width))
        panel.setFrame(NSRect(x: x.rounded(), y: y.rounded(), width: width, height: height), display: true)
        hosting.frame = NSRect(x: 0, y: 0, width: width, height: height)
        if panel.parent !== parent || !panel.isVisible {
            panel.parent?.removeChildWindow(panel)
            parent.addChildWindow(panel, ordered: .above)
        }
    }

    @MainActor func close() {
        guard let window, window.isVisible else { return }
        window.parent?.removeChildWindow(window)
        window.orderOut(nil)
    }
}
#endif
