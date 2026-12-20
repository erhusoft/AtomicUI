#if os(macOS)
import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct CustomSceneTitleModifier: _SceneModifier {
    func body(content: _SceneModifier_Content<Self>) -> some Scene {
        EmptyScene()
    }
}

private struct EnvironmentProbe<Value: Equatable>: View {
    let keyPath: KeyPath<EnvironmentValues, Value>
    let record: (Value) -> Void
    @Environment(\.self) private var env

    var body: some View {
        record(env[keyPath: keyPath])
        return Text("probe")
    }
}

@MainActor @Suite(.serialized) struct InventoryGapClosureTests {
    @Test func viewAlignedScrollTargetBehaviorSnapsAndRespectsLimitBehavior() {
        let targets = [0.0, 100.0, 200.0, 300.0, 400.0].map {
            LayoutRect(x: 0, y: $0, width: 200, height: 100)
        }
        let context = ScrollTargetBehaviorContext(
            originalTarget: ScrollTarget(rect: CGRect(x: 0, y: 0, width: 200, height: 100)),
            velocity: CGVector(dx: 0, dy: 500),
            contentSize: CGSize(width: 200, height: 500),
            containerSize: CGSize(width: 200, height: 100),
            axes: .vertical,
            environment: EnvironmentValues(),
            layoutTargets: targets
        )

        var unrestricted = ScrollTarget(rect: CGRect(x: 0, y: 340, width: 200, height: 100))
        ViewAlignedScrollTargetBehavior(limitBehavior: .never).updateTarget(&unrestricted, context: context)
        #expect(unrestricted.rect.origin.y == 300)

        var byOne = ScrollTarget(rect: CGRect(x: 0, y: 340, width: 200, height: 100))
        ViewAlignedScrollTargetBehavior(limitBehavior: .alwaysByOne).updateTarget(&byOne, context: context)
        #expect(byOne.rect.origin.y == 100)

        var byFew = ScrollTarget(rect: CGRect(x: 0, y: 410, width: 200, height: 100))
        ViewAlignedScrollTargetBehavior(limitBehavior: .alwaysByFew).updateTarget(&byFew, context: context)
        #expect(byFew.rect.origin.y == 300)
    }

    @Test func internalModifiersPropagateEnvironmentFocusAndCoordinateSpaces() {
        var ignoresInvert = false
        var identified: [AnyHashable] = []

        let view = VStack {
            WindowLayoutRoot()
            EnvironmentProbe(keyPath: \._accessibilityIgnoresInvertColors) { ignoresInvert = $0 }
                .modifier(_AccessibilityIgnoresInvertColorsViewModifier(active: true))
            EnvironmentProbe(keyPath: \._identifiedViews) { identified = $0 }
                .modifier(_IdentifiedModifier(identifier: "card-1"))
            Text("focusable")
                .modifier(_DefaultFocusModifier())
            Text("bounds1")
                .modifier(_ScrollViewBoundsModifier(coordinateSpace: "scroll-a"))
            Text("bounds2")
                .modifier(_ScrollViewBoundsModifier2(coordinateSpace: "scroll-b"))
        }

        let screen = Screen(view, width: 240, height: 160)
        #expect(ignoresInvert == true)
        #expect(identified == [AnyHashable("card-1")])
        #expect(screen.strings.contains("focusable"))
        #expect(screen.strings.contains("bounds1"))
        #expect(screen.strings.contains("bounds2"))
    }

    @Test func sceneModifierComposesSceneBody() {
        let modified = EmptyScene().modifier(CustomSceneTitleModifier())
        #expect(modified._makeAndPresentNativeWindows().isEmpty)
    }
}
#endif
