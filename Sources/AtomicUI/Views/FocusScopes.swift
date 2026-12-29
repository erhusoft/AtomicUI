import Foundation
@_spi(Host) import AtomicCore

/// The views that ask for the keyboard to start with, by the scope each belongs to.
@MainActor final class _FocusScopes {
    static let shared = _FocusScopes()

    private struct Entry {
        let id: UUID
        let ask: () -> Void
        var hasFocus = false
    }

    private var scopes: [Namespace.ID: [Entry]] = [:]

    /// Adds a view, which gets the keyboard unless another of its scope has it.
    func add(_ id: UUID, in scope: Namespace.ID, ask: @escaping () -> Void) {
        let isFree = scopes[scope, default: []].allSatisfy { !$0.hasFocus }
        // Of several that appear at once, the first gets it.
        scopes[scope, default: []].append(Entry(id: id, ask: ask, hasFocus: isFree))
        if isFree { ask() }
    }

    func remove(_ id: UUID, in scope: Namespace.ID) {
        scopes[scope]?.removeAll { $0.id == id }
        if scopes[scope]?.isEmpty == true { scopes[scope] = nil }
    }

    func set(_ hasFocus: Bool, for id: UUID, in scope: Namespace.ID) {
        guard let index = scopes[scope]?.firstIndex(where: { $0.id == id }) else { return }
        scopes[scope]![index].hasFocus = hasFocus
    }

    /// Gives the keyboard back to the first view of a scope that asks for it.
    func reset(_ scope: Namespace.ID) {
        scopes[scope]?.first?.ask()
    }
}

private struct FocusScopeIDsKey: EnvironmentKey {
    static let defaultValue: [Namespace.ID] = []
}

extension EnvironmentValues {
    var _focusScopes: [Namespace.ID] {
        get { self[FocusScopeIDsKey.self] }
        set { self[FocusScopeIDsKey.self] = newValue }
    }
}

private struct DefaultFocusModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let isPreferred: Bool
    let scope: Namespace.ID
    @State private var isFocused = false
    @State private var id = UUID()
    @Environment(\._focusScopes) private var focusScopes

    func body(content: Content) -> some View {
        let (id, scope, focused) = (id, scope, $isFocused)
        let active = isPreferred && focusScopes.contains(scope)
        let ask = _Unchecked(value: { focused.wrappedValue = true })
        func follow(_ isActive: Bool) {
            MainActor.assumeIsolated {
                _FocusScopes.shared.remove(id, in: scope)
                if isActive { _FocusScopes.shared.add(id, in: scope, ask: ask.value) }
            }
        }
        return content
            ._standardFocusRequest(get: { focused.wrappedValue }, set: { hasFocus in
                focused.wrappedValue = hasFocus
                MainActor.assumeIsolated { _FocusScopes.shared.set(hasFocus, for: id, in: scope) }
            })
            .onAppear { follow(active) }
            .onChange(of: active) { _, now in follow(now) }
            .onDisappear { follow(false) }
    }
}

nonisolated extension View {
    /// Gives this view the keyboard when its scope appears, and when `resetFocus` asks for it again
    /// (`SwiftUI.View.prefersDefaultFocus(_:in:)`).
    nonisolated public func prefersDefaultFocus(_ prefersDefaultFocus: Bool = true, in namespace: Namespace.ID) -> some View {
        modifier(DefaultFocusModifier(isPreferred: prefersDefaultFocus, scope: namespace))
    }

    /// Makes this view the scope that a namespace names so descendant `prefersDefaultFocus(_:in:)` modifiers
    /// participate in `namespace` (`SwiftUI.View.focusScope(_:)`).
    nonisolated public func focusScope(_ namespace: Namespace.ID) -> some View {
        transformEnvironment(\._focusScopes) { $0.append(namespace) }
    }
}

/// Gives the keyboard back to the view of a scope that has it to start with (`SwiftUI.ResetFocusAction`).
public struct ResetFocusAction {
    private let action: (Namespace.ID) -> Void

    @_spi(Host) public init(action: @escaping (Namespace.ID) -> Void) { self.action = action }

    public func callAsFunction(in namespace: Namespace.ID) { action(namespace) }
}

extension EnvironmentValues {
    /// Gives the keyboard back to the view that asks for it in a scope (`SwiftUI.EnvironmentValues.resetFocus`).
    public var resetFocus: ResetFocusAction {
        ResetFocusAction { scope in MainActor.assumeIsolated { _FocusScopes.shared.reset(scope) } }
    }
}
