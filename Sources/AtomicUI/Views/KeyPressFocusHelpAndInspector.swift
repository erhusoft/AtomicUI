import Foundation
@_spi(Host) import AtomicCore

// MARK: - Key presses

nonisolated extension View {
    /// Runs `action` when `key` is pressed or held while this view or one inside has the keyboard
    /// (`SwiftUI.View.onKeyPress(_:action:)`).
    nonisolated public func onKeyPress(_ key: KeyEquivalent, action: @escaping () -> KeyPress.Result) -> some View {
        onKeyPress(keys: [key], phases: [.down, .repeat]) { _ in action() }
    }

    /// Runs `action` at the `phases` of `key` while this view or one inside has the keyboard
    /// (`SwiftUI.View.onKeyPress(_:phases:action:)`).
    nonisolated public func onKeyPress(
        _ key: KeyEquivalent, phases: KeyPress.Phases, action: @escaping (KeyPress) -> KeyPress.Result
    ) -> some View {
        onKeyPress(keys: [key], phases: phases, action: action)
    }

    /// Runs `action` at the `phases` of any of `keys` while this view or one inside has the keyboard
    /// (`SwiftUI.View.onKeyPress(keys:phases:action:)`).
    nonisolated public func onKeyPress(
        keys: Set<KeyEquivalent>, phases: KeyPress.Phases = [.down, .repeat],
        action: @escaping (KeyPress) -> KeyPress.Result
    ) -> some View {
        _onKeyPress(phases: phases, matching: { keys.contains($0.key) }, action: action)
    }

    /// Runs `action` at the `phases` of a key that types only characters of `characters`, while this view or one
    /// inside has the keyboard (`SwiftUI.View.onKeyPress(characters:phases:action:)`).
    nonisolated public func onKeyPress(
        characters: CharacterSet, phases: KeyPress.Phases = [.down, .repeat],
        action: @escaping (KeyPress) -> KeyPress.Result
    ) -> some View {
        _onKeyPress(phases: phases, matching: { press in
            !press.characters.isEmpty && press.characters.unicodeScalars.allSatisfy(characters.contains)
        }, action: action)
    }

    /// Runs `action` at the `phases` of any key while this view or one inside has the keyboard
    /// (`SwiftUI.View.onKeyPress(phases:action:)`).
    nonisolated public func onKeyPress(
        phases: KeyPress.Phases = [.down, .repeat], action: @escaping (KeyPress) -> KeyPress.Result
    ) -> some View {
        _onKeyPress(phases: phases, matching: { _ in true }, action: action)
    }

    nonisolated private func _onKeyPress(
        phases: KeyPress.Phases, matching: @escaping (KeyPress) -> Bool, action: @escaping (KeyPress) -> KeyPress.Result
    ) -> some View {
        _onKeyInput { input in
            let phase: KeyPress.Phases = switch input.phase {
            case .down: .down
            case .repeat: .repeat
            case .up: .up
            }
            let press = KeyPress(
                phase: phase, key: KeyEquivalent(input.key), characters: input.characters, modifiers: input.modifiers)
            guard phases.contains(phase), matching(press) else { return false }
            return action(press) == .handled
        }
    }
}

// MARK: - Focus

private struct IsFocusedKey: EnvironmentKey {
    static let defaultValue = false
}

private struct FocusEffectKey: EnvironmentKey {
    static let defaultValue = true
}

extension EnvironmentValues {
    /// Whether the nearest focusable view around has the keyboard (`SwiftUI.EnvironmentValues.isFocused`).
    public var isFocused: Bool {
        get { self[IsFocusedKey.self] }
        set { self[IsFocusedKey.self] = newValue }
    }

    /// Whether focusable views show a ring while they have the keyboard
    /// (`SwiftUI.EnvironmentValues.isFocusEffectEnabled`).
    public var isFocusEffectEnabled: Bool {
        get { self[FocusEffectKey.self] }
        set { self[FocusEffectKey.self] = newValue }
    }
}

/// A view that takes the keyboard when it, or a view inside, is clicked, or when Tab reaches it.
private struct FocusableView<Content: View>: _RemoveGlobalActorIsolation, View, _ViewAround {
    let isFocusable: Bool
    let content: Content
    @State private var isFocused = false
    @Environment(\.isFocusEffectEnabled) private var showsRing

    var body: some View {
        let focused = isFocused && isFocusable
        return content
            .environment(\.isFocused, focused)
            .overlay {
                if focused && showsRing {
                    RoundedRectangle(cornerRadius: 4).stroke(Color.accentColor.opacity(0.5), lineWidth: 3)
                }
            }
            ._focusable(isFocusable) { isFocused = $0 }
    }
}

nonisolated extension View {
    /// Lets this view take the keyboard when it or a view inside is clicked, or when Tab reaches it
    /// (`SwiftUI.View.focusable(_:)`).
    nonisolated public func focusable(_ isFocusable: Bool = true) -> some View {
        FocusableView(isFocusable: isFocusable, content: self)
    }

    /// Lets this view take the keyboard. Every kind of interaction gives it here
    /// (`SwiftUI.View.focusable(_:interactions:)`).
    nonisolated public func focusable(_ isFocusable: Bool = true, interactions: FocusInteractions) -> some View {
        focusable(isFocusable)
    }

    /// Hides the ring of the focusable views inside while they have the keyboard
    /// (`SwiftUI.View.focusEffectDisabled(_:)`).
    nonisolated public func focusEffectDisabled(_ disabled: Bool = true) -> some View {
        environment(\.isFocusEffectEnabled, !disabled)
    }

    /// Puts `value` in the focus state when this view appears with nothing focused there, so the view tied to that
    /// value starts with the keyboard (`SwiftUI.View.defaultFocus(_:_:priority:)`).
    nonisolated public func defaultFocus<V: Hashable>(
        _ binding: FocusState<V>.Binding, _ value: V, priority: DefaultFocusEvaluationPriority = .automatic
    ) -> some View {
        onAppear {
            if isUnfocused(binding.wrappedValue) { binding.wrappedValue = value }
        }
    }
}

/// Whether a focus state says that nothing has the keyboard: `false`, or `nil`.
private func isUnfocused(_ value: Any) -> Bool {
    if let flag = value as? Bool { return !flag }
    let mirror = Mirror(reflecting: value)
    return mirror.displayStyle == .optional && mirror.children.isEmpty
}

// MARK: - Help

nonisolated extension View {
    /// Shows `text` as a tooltip while the pointer rests on this view (`SwiftUI.View.help(_:)`).
    nonisolated public func help(_ textKey: LocalizedStringKey) -> some View {
        _help(textKey.plainString)
    }

    /// Shows `text` as a tooltip while the pointer rests on this view (`SwiftUI.View.help(_:)`).
    nonisolated public func help(_ text: Text) -> some View {
        _help(text.rawString)
    }

    /// Shows `text` as a tooltip while the pointer rests on this view (`SwiftUI.View.help(_:)`).
    @_disfavoredOverload
    nonisolated public func help<S: StringProtocol>(_ text: S) -> some View {
        _help(String(text))
    }
}

// MARK: - Inspector

/// The width the content of an inspector asks for.
private struct InspectorWidthKey: PreferenceKey {
    static let defaultValue: CGFloat? = nil

    static func reduce(value: inout CGFloat?, nextValue: () -> CGFloat?) {
        value = nextValue() ?? value
    }
}

/// A view with an inspector beside it, at its trailing edge, while it is presented.
private struct InspectorView<Main: View, Inspector: View>: _RemoveGlobalActorIsolation, View {
    @Binding var isPresented: Bool
    let main: Main
    let inspector: Inspector
    @State private var width: CGFloat?
    @Environment(\._windowReference) private var windowReference

    var body: some View {
        #if os(macOS)
        let isPresented = $isPresented
        windowReference?.inspector = _WindowPane(isShown: isPresented.wrappedValue) { isPresented.wrappedValue.toggle() }
        #endif
        return columns
    }

    private var columns: some View {
        HStack(spacing: 0) {
            main.frame(maxWidth: .infinity, maxHeight: .infinity)
            if isPresented {
                Color(white: 0.85).frame(width: 1)
                inspector
                    .onPreferenceChange(InspectorWidthKey.self) { width = $0 }
                    .frame(width: width ?? 270)
                    .frame(maxHeight: .infinity)
            }
        }
    }
}

nonisolated extension View {
    /// Shows `content` in a column at the trailing edge of this view while `isPresented` is true
    /// (`SwiftUI.View.inspector(isPresented:content:)`).
    nonisolated public func inspector<V: View>(
        isPresented: Binding<Bool>, @ViewBuilder content: () -> V
    ) -> some View {
        InspectorView(isPresented: isPresented, main: self, inspector: content())
    }

    /// Sets the width of the inspector column this view is the content of
    /// (`SwiftUI.View.inspectorColumnWidth(_:)`).
    nonisolated public func inspectorColumnWidth(_ width: Double) -> some View {
        preference(key: InspectorWidthKey.self, value: width)
    }

    /// Sets the width of the inspector column this view is the content of; the column takes `ideal`
    /// (`SwiftUI.View.inspectorColumnWidth(min:ideal:max:)`).
    nonisolated public func inspectorColumnWidth(min: CGFloat? = nil, ideal: Double, max: CGFloat? = nil) -> some View {
        inspectorColumnWidth(Swift.min(Swift.max(ideal, min ?? ideal), max ?? ideal))
    }
}
