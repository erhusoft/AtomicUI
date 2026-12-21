import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("WindowStyle and SceneModifier Tests")
@MainActor
struct WindowStyleAndSceneModifierTests {

    @Test("WindowStyle protocol and built-in styles")
    func windowStyleBasics() {
        let defaultStyle = DefaultWindowStyle()
        let hiddenTitleBar = HiddenTitleBarWindowStyle()
        let plain = PlainWindowStyle()
        let titleBar = TitleBarWindowStyle()

        #expect(type(of: defaultStyle) == DefaultWindowStyle.self)
        #expect(type(of: hiddenTitleBar) == HiddenTitleBarWindowStyle.self)
        #expect(type(of: plain) == PlainWindowStyle.self)
        #expect(type(of: titleBar) == TitleBarWindowStyle.self)
    }

    @Test("Scene.windowStyle modifier and static style accessors")
    @MainActor
    func windowStyleSceneModifier() {
        let scene = WindowGroup {
            Text("Window Content")
        }

        let styledDefault = scene.windowStyle(.automatic)
        let styledHidden = scene.windowStyle(.hiddenTitleBar)
        let styledPlain = scene.windowStyle(.plain)
        let styledTitleBar = scene.windowStyle(.titleBar)

        _ = type(of: styledDefault)
        _ = type(of: styledHidden)
        _ = type(of: styledPlain)
        _ = type(of: styledTitleBar)
    }

    // Custom SceneModifier
    struct TestSceneModifier: _SceneModifier {
        func body(content: _SceneModifier_Content<Self>) -> some Scene {
            content
        }
    }

    @Test("_SceneModifier and _SceneModifier_Content")
    @MainActor
    func sceneModifierBasics() {
        let modifier = TestSceneModifier()
        let scene = WindowGroup {
            Text("Scene Content")
        }

        let modified = scene.modifier(modifier)
        _ = type(of: modified)

        let markerTest = _LimitedAvailabilitySceneMarkerTest()
        #expect(markerTest.isMarker)
    }

    struct _LimitedAvailabilitySceneMarkerTest: _LimitedAvailabilitySceneMarker {
        var isMarker: Bool { true }
    }
}
