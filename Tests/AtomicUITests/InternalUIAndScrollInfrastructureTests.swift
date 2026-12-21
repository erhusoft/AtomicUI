import Testing
import Foundation
@testable import AtomicUI
import AtomicCore

@Suite("Internal UI Modifiers, Effects, Layouts, and Scroll Infrastructure Tests")
@MainActor
struct InternalUIAndScrollInfrastructureTests {

    @Test
    func projectionEffectUsesTheAssignedPlatformTransform() {
        var effect = _ProjectionEffect(transform: .identity)
        effect.transform = .init(a: 2, b: 0.5, c: -1, d: 3, tx: 12, ty: -8)
        let projection = effect.effectValue(size: .init(width: 50, height: 20))
        #expect(projection == ProjectionTransform(m11: 2, m12: 0.5, m13: 0,
                                                   m21: -1, m22: 3, m23: 0,
                                                   m31: 12, m32: -8, m33: 1))
        effect.transform.tx += 5
        #expect(effect.effectValue(size: .zero).m31 == 17)
    }

    @Test("_GridUnsizedAxesModifier, _HoverRegionModifier, _HoverTableRowModifier")
    @MainActor
    func testGridAndHoverModifiers() {
        let unsized = _GridUnsizedAxesModifier(axes: .horizontal)
        #expect(unsized.axes == .horizontal)

        let hoverRegion = _HoverRegionModifier(isEnabled: true)
        #expect(hoverRegion.isEnabled == true)

        let hoverTableRow = _HoverTableRowModifier()
        #expect(type(of: hoverTableRow) == _HoverTableRowModifier.self)
    }

    @Test("_IdentifiedModifier, _IdentifiedViewsKey, _IndefiniteSymbolEffectModifier")
    func testIdentifiedAndSymbolEffect() {
        let identifiedMod = _IdentifiedModifier(identifier: "item-42")
        #expect(identifiedMod.identifier == AnyHashable("item-42"))

        let defaultViews = _IdentifiedViewsKey.defaultValue
        #expect(defaultViews.isEmpty)

        let symbolMod = _IndefiniteSymbolEffectModifier(isActive: true)
        #expect(symbolMod.isActive == true)
    }

    @Test("_IsLinkedGroupTraitKey, _LayoutDirectionBehaviorEffect, _ListValue, _MenuBarExtraValue")
    func testTraitsAndInternalValues() {
        let traitKey = _IsLinkedGroupTraitKey.defaultValue
        #expect(traitKey == false)

        let effect = _LayoutDirectionBehaviorEffect(behavior: 1)
        #expect(effect.behavior == 1)

        let listVal = _ListValue()
        #expect(type(of: listVal) == _ListValue.self)

        let menuBarVal = _MenuBarExtraValue()
        #expect(type(of: menuBarVal) == _MenuBarExtraValue.self)
    }

    @Test("_ModifiersGesture, _NavigationDestinationCollection, _OverlayLayout")
    @MainActor
    func testGesturesAndOverlayLayout() {
        struct DummyGesture: Gesture {
            typealias Value = Void
            var body: Never { fatalError() }
        }

        let modGesture = _ModifiersGesture(gesture: DummyGesture(), modifiers: .command)
        #expect(modGesture.modifiers == .command)

        let destinations = _NavigationDestinationCollection()
        #expect(type(of: destinations) == _NavigationDestinationCollection.self)

        let overlay = _OverlayLayout(alignment: .center)
        #expect(overlay.alignment == .center)
    }

    @Test("_PagingView, _PagingViewConfig, _PickerValue, _ProjectionEffect, _PullDownButton")
    @MainActor
    func testPagingAndPullDownControls() {
        let config = _PagingViewConfig(pageIndex: 1)
        #expect(config.pageIndex == 1)

        let paging = _PagingView(config: config) {
            Text("Page 1")
            Text("Page 2")
        }
        let _ = paging.body

        let pickerVal = _PickerValue()
        #expect(type(of: pickerVal) == _PickerValue.self)

        let projection = _ProjectionEffect(transform: CGAffineTransform.identity)
        #expect(projection.transform == CGAffineTransform.identity)

        let pullDown = _PullDownButton(label: Text("Select")) {
            Button("Choice 1") {}
        }
        let _ = pullDown.body
    }

    @Test("_SceneInputs, _SceneOutputs, _ScrollView, _ScrollViewBoundsModifiers, _ScrollViewConfig, _ScrollViewProxy")
    @MainActor
    func testSceneAndScrollInfrastructure() {
        let inputs = _SceneInputs()
        #expect(type(of: inputs) == _SceneInputs.self)

        let outputs = _SceneOutputs()
        #expect(type(of: outputs) == _SceneOutputs.self)

        let scrollConfig = _ScrollViewConfig(showsIndicators: true)
        #expect(scrollConfig.showsIndicators == true)

        let scrollView = _ScrollView(config: scrollConfig) {
            Text("Scroll Content")
        }
        let _ = scrollView.body

        let boundsMod = _ScrollViewBoundsModifier(coordinateSpace: "customSpace")
        #expect(boundsMod.coordinateSpace == "customSpace")

        let boundsMod2 = _ScrollViewBoundsModifier2(coordinateSpace: "customSpace2")
        #expect(boundsMod2.coordinateSpace == "customSpace2")

        let proxy = _ScrollViewProxy()
        #expect(type(of: proxy) == _ScrollViewProxy.self)
    }
}
