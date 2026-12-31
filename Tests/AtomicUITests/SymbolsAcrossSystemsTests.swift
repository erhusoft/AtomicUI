import Foundation
import Testing
@testable import AtomicUI

/// Symbol effects and asset resources through AtomicSymbols and AtomicDeveloperToolsSupport: on macOS Apple's
/// frameworks, on Windows ours with Apple's names and fields.
@Suite struct SymbolsAcrossSystemsTests {
    @Test func theOptionsOfAnEffectAreRead() {
        #expect(SymbolEffectSettings(.repeat(3)).repeatCount == 3)
        #expect(SymbolEffectSettings(.nonRepeating).repeatCount == 1)
        #expect(SymbolEffectSettings(.repeating).repeatCount == nil)
        #expect(SymbolEffectSettings(.repeat(.periodic(2, delay: 0.5))).repeatCount == 2)
        #expect(SymbolEffectSettings(.default).repeatCount == nil && SymbolEffectSettings(.default).speed == 1)
        #expect(SymbolEffectSettings(.default.speed(2)).speed == 2)
        #expect(SymbolEffectSettings(.speed(0)).speed == 1)
        #expect(SymbolEffectSettings(.repeat(0)).repeatCount == 1)
    }

    @Test func eachEffectMovesTheSymbolItsWay() {
        #expect(SymbolMotion(BounceSymbolEffect.bounce)?.kind == .scale(1.2))
        #expect(SymbolMotion(BounceSymbolEffect.bounce.down.byLayer)?.kind == .scale(0.85))
        #expect(SymbolMotion(ScaleSymbolEffect.scale.down)?.kind == .hold(0.8))
        #expect(SymbolMotion(ScaleSymbolEffect.scale)?.kind == .hold(1.2))
        #expect(SymbolMotion(RotateSymbolEffect.rotate)?.kind == .turn(360))
        #expect(SymbolMotion(RotateSymbolEffect.rotate.counterClockwise)?.kind == .turn(-360))
        #expect(SymbolMotion(PulseSymbolEffect.pulse)?.kind == .fade(0.35))
        #expect(SymbolMotion(VariableColorSymbolEffect.variableColor.iterative)?.kind == .fade(0.5))
        #expect(SymbolMotion(AppearSymbolEffect.appear.up)?.kind == .hide(whenActive: false))
        #expect(SymbolMotion(DisappearSymbolEffect.disappear)?.kind == .hide(whenActive: true))
        #expect(SymbolMotion(BreatheSymbolEffect.breathe.plain)?.kind == .scale(1.1))
        let wiggle = SymbolMotion(WiggleSymbolEffect.wiggle.left)
        #expect(wiggle?.kind == .turn(12) && wiggle?.phases == [0, 1, -1])
        #expect(SymbolMotion(ReplaceSymbolEffect.replace) == nil)
    }

    @Test func effectsAreEqualByWhatTheyAskFor() {
        #expect(BounceSymbolEffect.bounce != BounceSymbolEffect.bounce.up)
        #expect(BounceSymbolEffect.bounce.up == BounceSymbolEffect.bounce.up)
        #expect(BounceSymbolEffect.bounce.configuration != PulseSymbolEffect.pulse.configuration)
        #expect(SymbolEffectOptions.default == .speed(1))
        #expect(SymbolEffectOptions.repeat(1) == .nonRepeating)
        #expect(ReplaceSymbolEffect.downUp == ReplaceSymbolEffect.replace.downUp)
    }

    @Test func aTransitionOfSymbolsPlaysAtTheSpeedOfItsOptions() {
        #expect(SymbolEffectTransition(effect: .appear, options: .speed(3)).speed == 3)
        #expect(SymbolEffectTransition().speed == 1)
        _ = ContentTransition.symbolEffect(.replace.magic(fallback: .replace.offUp), options: .default)
    }

    @Test func resourcesAreFoundByTheirNameAndBundle() {
        let image = ImageResource(name: "Logo", bundle: .main)
        #expect(image == ImageResource(name: "Logo", bundle: .main))
        #expect(image != ImageResource(name: "Other", bundle: .main))
        #expect(ColorResource(name: "Accent", bundle: .main) == ColorResource(name: "Accent", bundle: .main))
        if case let .fixed(width, height) = PreviewLayout.fixed(width: 10, height: 20) {
            #expect(width == 10 && height == 20)
        }
    }
}
