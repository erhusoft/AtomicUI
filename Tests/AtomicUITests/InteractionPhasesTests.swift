import Testing
import Foundation
@testable import AtomicUI
@_spi(Host) @testable import AtomicCore

@Suite("InteractionPhasesTests")
@MainActor
struct InteractionPhasesTests {
    @Test
    func testScenePhaseComparisonAndEnvironment() {
        #expect(ScenePhase.background < ScenePhase.inactive)
        #expect(ScenePhase.inactive < ScenePhase.active)

        var env = EnvironmentValues()
        #expect(env.scenePhase == .background)
        env.scenePhase = .background
        #expect(env.scenePhase == .background)
    }

    @Test
    func testHoverPhase() {
        let active = HoverPhase.active(CGPoint(x: 10, y: 20))
        #expect(active.isHovering)

        let ended = HoverPhase.ended
        #expect(!ended.isHovering)
    }

    @Test
    func testDropOperationAndSidebarRowSize() {
        #expect(DropOperation.copy != DropOperation.move)
        #expect(SidebarRowSize.allCases.count == 3)

        var env = EnvironmentValues()
        #expect(env.sidebarRowSize == .medium)
        env.sidebarRowSize = .large
        #expect(env.sidebarRowSize == .large)
    }

    @Test
    func testScrollTransitionPhase() {
        #expect(ScrollTransitionPhase.identity.isIdentity)
        #expect(!ScrollTransitionPhase.topLeading.isIdentity)
        #expect(ScrollTransitionPhase.topLeading.value == -1.0)
        #expect(ScrollTransitionPhase.identity.value == 0.0)
        #expect(ScrollTransitionPhase.bottomTrailing.value == 1.0)
    }

    @Test
    func testViewModifiersIntegration() {
        let view = Text("Phase Test")
            .sidebarRowSize(.small)
            .onContinuousHover { phase in
                _ = phase
            }
            .scrollTransition { content, phase in
                content.opacity(phase.isIdentity ? 1.0 : 0.5)
            }

        let _ = view
    }
}
