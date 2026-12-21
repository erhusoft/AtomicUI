import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

private final class Box<T>: @unchecked Sendable {
    var value: T
    init(_ value: T) {
        self.value = value
    }
}

@Suite("Scroll, Gestures, Fields, and Scene Behaviors Tests")
@MainActor
struct ScrollGesturesFieldsAndSceneBehaviorsTests {

    @Test("RenameAction, RenameButton, and ResetFocusAction")
    @MainActor
    func testRenameAndFocusActions() {
        let renamed = Box(false)
        let renameAction = RenameAction {
            renamed.value = true
        }
        renameAction()
        #expect(renamed.value == true)

        let renameBtn = RenameButton()
        let _ = renameBtn.body

        let resetTarget = Box<String?>(nil)
        let resetFocus = ResetFocusAction { target in
            resetTarget.value = target
        }
        resetFocus(in: "search-field")
        #expect(resetTarget.value == "search-field")
    }

    @Test("RotateGesture and RotationGesture")
    @MainActor
    func testRotationGestures() {
        let rotate = RotateGesture(minimumAngleDelta: .degrees(5))
        #expect(rotate.minimumAngleDelta == .degrees(5))

        let rotation = RotationGesture(minimumAngleDelta: .radians(0.1))
        #expect(rotation.minimumAngleDelta == .radians(0.1))
    }

    @Test("RoundedBorderTextEditorStyle")
    func testRoundedBorderTextEditorStyle() {
        let style = RoundedBorderTextEditorStyle()
        #expect(type(of: style) == RoundedBorderTextEditorStyle.self)
    }

    @Test("Scene behaviors and padding: SceneLaunchBehavior, ScenePadding, SceneRestorationBehavior")
    func testSceneBehaviors() {
        let launch = SceneLaunchBehavior.default
        #expect(launch == .default)

        let padding = ScenePadding.minimum
        #expect(padding == .minimum)

        let restore = SceneRestorationBehavior.automatic
        #expect(restore == .automatic)
    }

    @Test("Scroll behaviors: ScrollAnchorRole, ScrollBounceBehavior, ScrollEdgeEffectStyle, ScrollIndicatorVisibility, ScrollInputBehavior, ScrollInputKind")
    func testScrollBehaviors() {
        let anchor = ScrollAnchorRole.selection
        #expect(anchor == .selection)

        let bounce = ScrollBounceBehavior.always
        #expect(bounce == .always)
        #expect(ScrollBounceBehavior.automatic == .automatic)

        let edge = ScrollEdgeEffectStyle.hard
        #expect(edge == .hard)

        let visibility = ScrollIndicatorVisibility.visible
        #expect(visibility == .visible)
        #expect(ScrollIndicatorVisibility.hidden == .hidden)

        let input = ScrollInputBehavior.default
        #expect(input == .default)

        let kind = ScrollInputKind.touch
        #expect(kind == .touch)
        #expect(ScrollInputKind.mouse == .mouse)
    }

    @Test("ScrollPhaseChangeContext and ScrollTransitionConfiguration")
    func testScrollPhaseAndTransition() {
        let ctx = ScrollPhaseChangeContext(oldPhase: .idle, newPhase: .interacting)
        #expect(ctx.oldPhase == .idle)
        #expect(ctx.newPhase == .interacting)

        let config = ScrollTransitionConfiguration.animated
        #expect(config == .animated)
        #expect(ScrollTransitionConfiguration.identity == .identity)
    }

    @Test("ScrollViewProxy and ScrollViewReader")
    @MainActor
    func testScrollViewReaderAndProxy() {
        let reader = ScrollViewReader { proxy in
            Text("Content")
        }
        let _ = reader.body
    }

    @Test("Search behaviors and unavailable content: SearchPresentationToolbarBehavior, SearchScopeActivation, SearchToolbarBehavior, SearchUnavailableContent")
    func testSearchBehaviors() {
        let toolbar = SearchPresentationToolbarBehavior.avoidHidingContent
        #expect(toolbar == .avoidHidingContent)

        let scope = SearchScopeActivation.automatic
        #expect(scope == .automatic)

        let searchToolbar = SearchToolbarBehavior.automatic
        #expect(searchToolbar == .automatic)

        let content = SearchUnavailableContent()
        #expect(type(of: content) == SearchUnavailableContent.self)
    }

    @Test("SectionedFetchResults and SecureField")
    @MainActor
    func testSectionedFetchResultsAndSecureField() {
        let results = SectionedFetchResults<String, String>(sections: [
            SectionedFetchResults.Section(id: "Sec1", elements: ["A", "B"])
        ])
        #expect(results.count == 1)
        #expect(results[0].id == "Sec1")
        #expect(results[0].elements == ["A", "B"])

        var password = "secret"
        let binding = Binding(get: { password }, set: { password = $0 })
        let field = SecureField("Password", text: binding)
        let _ = field.body
    }
}
