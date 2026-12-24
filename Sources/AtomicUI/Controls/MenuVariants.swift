import AtomicCore

// MARK: - Alternates

nonisolated extension View {
    /// Shows another view in place of this one while the given keys are held: in a menu, another item
    /// (`SwiftUI.View.modifierKeyAlternate(_:_:)`).
    nonisolated public func modifierKeyAlternate<V: View>(
        _ modifiers: EventModifiers, @ViewBuilder _ alternate: () -> V
    ) -> some View {
        modifier(_ModifierKeyAlternate(modifiers: modifiers, alternate: alternate()))
    }
}

private struct _ModifierKeyAlternate<Alternate: View>: _RemoveGlobalActorIsolation, ViewModifier {
    let modifiers: EventModifiers
    let alternate: Alternate
    @Environment(\._isInMenu) private var isInMenu
    @State private var isShown = false

    func body(content: Content) -> some View {
        if isInMenu {
            // The menu changes one for the other by itself, even while it is open.
            VStack {
                content
                alternate._menuItemTexts().environment(\._menuAlternate, modifiers)
            }
        } else {
            let modifiers = modifiers
            ZStack {
                if isShown { alternate } else { content }
            }
            .onModifierKeysChanged(mask: [.command, .shift, .option, .control]) { _, now in
                let shows = now == modifiers
                if shows != isShown { isShown = shows }
            }
        }
    }
}

// MARK: - Palettes

/// How the chosen options of a palette look (`SwiftUI.PaletteSelectionEffect`).
public struct PaletteSelectionEffect: Sendable, Equatable {
    let stateImages: _MenuStateImages?

    /// The look the system gives them.
    public static let automatic = PaletteSelectionEffect(stateImages: nil)

    /// With another variant of their symbol.
    public static func symbolVariant(_ variant: SymbolVariants) -> PaletteSelectionEffect {
        PaletteSelectionEffect(stateImages: .variant(variant))
    }

    /// As the options draw themselves.
    public static let custom = PaletteSelectionEffect(stateImages: .own)
}

private struct PaletteSelectionEffectKey: EnvironmentKey {
    static let defaultValue = PaletteSelectionEffect.automatic
}

extension EnvironmentValues {
    var _paletteSelectionEffect: PaletteSelectionEffect {
        get { self[PaletteSelectionEffectKey.self] }
        set { self[PaletteSelectionEffectKey.self] = newValue }
    }
}

nonisolated extension View {
    /// How the chosen options of the palettes within look (`SwiftUI.View.paletteSelectionEffect(_:)`).
    nonisolated public func paletteSelectionEffect(_ effect: PaletteSelectionEffect) -> some View {
        environment(\._paletteSelectionEffect, effect)
    }
}
