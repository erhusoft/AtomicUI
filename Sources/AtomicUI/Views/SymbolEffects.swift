#if canImport(Symbols)
import Foundation
import Symbols
@_spi(Host) import AtomicCore

// MARK: - Reading effects

/// What the options of a symbol effect ask for. Their fields are not public, so they are read by reflection.
struct SymbolEffectSettings: Equatable {
    var speed = 1.0
    /// How many times a discrete effect plays; `nil` when the options leave it to the effect.
    var repeatCount: Int?

    init(_ options: SymbolEffectOptions) {
        for child in Mirror(reflecting: options).children {
            switch child.label {
            case "speed": speed = (child.value as? Double).map { $0 > 0 ? $0 : 1 } ?? 1
            case "repeat":
                guard let option = Mirror(reflecting: child.value).children.first?.value else { continue }
                if let count = Mirror(reflecting: option).children.first?.value as? Int { repeatCount = Swift.max(count, 1) }
            default: break
            }
        }
    }
}

/// The value of a field of a symbol effect, such as whether it goes up, read by reflection.
private func field<T>(_ name: String, of effect: Any) -> T? {
    for child in Mirror(reflecting: effect).children where child.label == name {
        return Mirror(reflecting: child.value).children.first?.value as? T ?? child.value as? T
    }
    return nil
}

/// How a symbol moves while an effect plays: from rest (0) to full (1, or -1 for the other way).
struct SymbolMotion: Equatable {
    enum Kind: Equatable {
        /// Fades to the opacity.
        case fade(Double)
        /// Grows or shrinks to the scale.
        case scale(Double)
        /// Turns by the angle in degrees.
        case turn(Double)
        /// Stays scaled while active.
        case hold(Double)
        /// Hides when the effect is active (`true`) or inactive (`false`).
        case hide(whenActive: Bool)
    }

    var kind: Kind
    /// The steps an indefinite effect goes through, over and over.
    var phases: [Double] = [0, 1]
    /// How long one step takes at normal speed.
    var stepDuration = 0.5

    init(_ kind: Kind, phases: [Double] = [0, 1], stepDuration: Double = 0.5) {
        self.kind = kind
        self.phases = phases
        self.stepDuration = stepDuration
    }

    init?(_ effect: Any) {
        switch effect {
        case is PulseSymbolEffect: self.init(.fade(0.35))
        case is VariableColorSymbolEffect: self.init(.fade(0.5))
        case is BounceSymbolEffect:
            self.init(.scale(field("isUp", of: effect) == false ? 0.85 : 1.2), stepDuration: 0.2)
        case is ScaleSymbolEffect: self.init(.hold(field("isUp", of: effect) == false ? 0.8 : 1.2))
        case is AppearSymbolEffect: self.init(.hide(whenActive: false))
        case is DisappearSymbolEffect: self.init(.hide(whenActive: true))
        case is BreatheSymbolEffect: self.init(.scale(1.1), stepDuration: 0.8)
        case is RotateSymbolEffect:
            self.init(.turn(field("isClockwise", of: effect) == false ? -360 : 360), stepDuration: 1)
        case is Symbols.WiggleSymbolEffect: self.init(.turn(12), phases: [0, 1, -1], stepDuration: 0.12)
        default: return nil
        }
    }

    /// The pose at `t`: 0 is at rest, 1 is full.
    func pose(_ t: Double) -> (opacity: Double, scale: Double, degrees: Double) {
        switch kind {
        case let .fade(low): (1 - t * (1 - low), 1, 0)
        case let .scale(peak): (1, 1 + t * (peak - 1), 0)
        case let .turn(degrees): (1, 1, t * degrees)
        case .hold, .hide: (1, 1, 0)
        }
    }
}

private struct SymbolEffectsRemovedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    /// Whether symbol effects are turned off for the views inside.
    var symbolEffectsRemoved: Bool {
        get { self[SymbolEffectsRemovedKey.self] }
        set { self[SymbolEffectsRemovedKey.self] = newValue }
    }
}

// MARK: - Views

nonisolated private extension View {
    /// Applies only the change the motion makes.
    @ViewBuilder
    func posed(_ motion: SymbolMotion, _ t: Double) -> some View {
        let pose = motion.pose(t)
        switch motion.kind {
        case .fade: opacity(pose.opacity)
        case .scale: scaleEffect(pose.scale)
        case .turn: rotationEffect(.degrees(pose.degrees))
        case .hold, .hide: self
        }
    }
}

/// A symbol with an effect that plays, or holds, while it is active.
private struct IndefiniteSymbolEffectView<Content: View>: _RemoveGlobalActorIsolation, View {
    let content: Content
    let motion: SymbolMotion
    let settings: SymbolEffectSettings
    let isActive: Bool
    @Environment(\.symbolEffectsRemoved) private var removed

    var body: some View {
        let active = isActive && !removed
        let duration = motion.stepDuration / settings.speed
        switch motion.kind {
        case let .hide(whenActive):
            let hidden = !removed && isActive == whenActive
            content
                .opacity(hidden ? 0 : 1)
                .scaleEffect(hidden ? 0.5 : 1)
                .animation(.easeInOut(duration: 0.25 / settings.speed), value: hidden)
        case let .hold(scale):
            content.scaleEffect(active ? scale : 1).animation(.easeInOut(duration: duration), value: active)
        default:
            if active {
                content.phaseAnimator(motion.phases) { view, t in
                    view.posed(motion, t)
                } animation: { t in
                    // A turn starts again from where it ends, so going back to rest needs no animation.
                    if case .turn = motion.kind, motion.phases.count == 2, t == 0 { return nil }
                    if case .turn = motion.kind, motion.phases.count == 2 { return .linear(duration: duration) }
                    return .easeInOut(duration: duration)
                }
            } else {
                content
            }
        }
    }
}

/// A symbol with an effect that plays once each time a value changes.
private struct DiscreteSymbolEffectView<Content: View, Value: Equatable>: _RemoveGlobalActorIsolation, View {
    let content: Content
    let motion: SymbolMotion
    let settings: SymbolEffectSettings
    let value: Value
    @Environment(\.symbolEffectsRemoved) private var removed

    var body: some View {
        if removed {
            content
        } else {
            let step = motion.stepDuration / settings.speed
            let peaks = motion.phases.filter { $0 != 0 }
            let times = settings.repeatCount ?? 1
            content.keyframeAnimator(initialValue: 0.0, trigger: value) { view, t in
                view.posed(motion, t)
            } keyframes: { _ in
                KeyframeTrack {
                    for index in 0..<(times * peaks.count) {
                        CubicKeyframe(peaks[index % peaks.count], duration: step)
                    }
                    CubicKeyframe(0, duration: step)
                }
            }
        }
    }
}

nonisolated extension View {
    /// Plays `effect` on the symbols inside over and over, or holds it, while `isActive` is true
    /// (`SwiftUI.View.symbolEffect(_:options:isActive:)`).
    ///
    /// The effect moves the whole view: it fades, grows, shrinks or turns it. Layers are not animated apart.
    nonisolated public func symbolEffect<T: IndefiniteSymbolEffect & SymbolEffect>(
        _ effect: T, options: SymbolEffectOptions = .default, isActive: Bool = true
    ) -> some View {
        IndefiniteSymbolEffectView(
            content: self, motion: SymbolMotion(effect) ?? SymbolMotion(.fade(1)),
            settings: SymbolEffectSettings(options), isActive: isActive)
    }

    /// Plays `effect` on the symbols inside each time `value` changes
    /// (`SwiftUI.View.symbolEffect(_:options:value:)`).
    nonisolated public func symbolEffect<T: DiscreteSymbolEffect & SymbolEffect, U: Equatable>(
        _ effect: T, options: SymbolEffectOptions = .default, value: U
    ) -> some View {
        DiscreteSymbolEffectView(
            content: self, motion: SymbolMotion(effect) ?? SymbolMotion(.fade(1)),
            settings: SymbolEffectSettings(options), value: value)
    }

    /// Turns off the symbol effects of the views inside (`SwiftUI.View.symbolEffectsRemoved(_:)`).
    nonisolated public func symbolEffectsRemoved(_ isEnabled: Bool = true) -> some View {
        environment(\.symbolEffectsRemoved, isEnabled)
    }
}

extension ContentTransition {
    /// A symbol goes out as the one that replaces it comes in (`SwiftUI.ContentTransition.symbolEffect(_:options:)`).
    public static func symbolEffect<T: ContentTransitionSymbolEffect & SymbolEffect>(
        _ effect: T, options: SymbolEffectOptions = .default
    ) -> ContentTransition { ._symbolEffect(speed: SymbolEffectSettings(options).speed) }

    /// The replacement of the system for a symbol (`SwiftUI.ContentTransition.symbolEffect`).
    public static var symbolEffect: ContentTransition { ._symbolEffect(speed: 1) }
}
#else
@_spi(Host) import AtomicCore

private struct SymbolEffectsRemovedKey: EnvironmentKey {
    static let defaultValue = false
}

extension EnvironmentValues {
    var symbolEffectsRemoved: Bool {
        get { self[SymbolEffectsRemovedKey.self] }
        set { self[SymbolEffectsRemovedKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Turns off the symbol effects of the views inside (`SwiftUI.View.symbolEffectsRemoved(_:)`).
    nonisolated public func symbolEffectsRemoved(_ isEnabled: Bool = true) -> some View {
        environment(\.symbolEffectsRemoved, isEnabled)
    }
}

extension ContentTransition {
    /// The replacement of the system for a symbol (`SwiftUI.ContentTransition.symbolEffect`).
    public static var symbolEffect: ContentTransition { ._symbolEffect(speed: 1) }
}
#endif
