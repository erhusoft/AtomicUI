import Testing
import Foundation
import AtomicCore
@testable import AtomicUI

@Suite("AccessibilityRotorContent, NSHosting, and Test Protocols Tests")
struct AccessibilityRotorAndHostingTests {

    // 1. AccessibilityRotorContent
    @Test("AccessibilityRotorContent struct basics")
    func rotorContentBasics() {
        let content = AccessibilityRotorContent<String>(entries: [])
        #expect(content.entries.isEmpty)
    }

    // 2. _AnimatableView, _PerformanceTest, _ViewTest
    struct MyAnimatableView: _AnimatableView {
        var body: some View {
            Text("Animatable View")
        }
    }

    struct MyPerformanceTest: _PerformanceTest {
        var testName: String { "render" }
        func run() {}
    }

    struct MyViewTest: _ViewTest {
        var testName: String { "view-parity" }
        func run() {}
    }

    @Test("Test protocols: _AnimatableView, _PerformanceTest, _ViewTest")
    func testProtocolsBasics() {
        let animView = MyAnimatableView()
        #expect(type(of: animView.body) != nil)

        let perfTest = MyPerformanceTest()
        perfTest.run()
        #expect(perfTest.testName == "render")

        let vTest = MyViewTest()
        vTest.run()
        #expect(vTest.testName == "view-parity")
    }

    // 3. Enums: _IdentifiedViewTree, __App
    @Test("_IdentifiedViewTree and __App enums")
    func enumsBasics() {
        let tree = _IdentifiedViewTree.empty
        #expect(tree == .empty)

        let app = __App.default
        #expect(app == .default)
    }

    // 4. NSHostingView, NSHostingController, NSHostingMenu, NSHostingSceneRepresentation
    @Test("NSHosting family classes")
    @MainActor
    func nsHostingFamilyBasics() {
        let hostingView = NSHostingView(rootView: Text("Hello Host"))
        #expect(type(of: hostingView.rootView) == Text.self)

        let hostingController = NSHostingController(rootView: Text("Hello Controller"))
        #expect(type(of: hostingController.rootView) == Text.self)

        let hostingMenu = NSHostingMenu(rootView: Text("Hello Menu"))
        #expect(type(of: hostingMenu.rootView) == Text.self)

        let sceneRepresentation = NSHostingSceneRepresentation()
        #expect(type(of: sceneRepresentation) == NSHostingSceneRepresentation.self)
    }
}
