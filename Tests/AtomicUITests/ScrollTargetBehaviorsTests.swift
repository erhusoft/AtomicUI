import Testing
import Foundation
#if canImport(CoreGraphics)
#if canImport(CoreGraphics)
import CoreGraphics
#endif
#elseif canImport(AtomicGraphics)
import AtomicGraphics
#endif
import AtomicCore
@testable import AtomicUI

@Suite("ScrollTargetBehaviorsTests")
@MainActor
struct ScrollTargetBehaviorsTests {

    @Test("ScrollTargetBehaviorProperties equality")
    func testProperties() {
        let p1 = ScrollTargetBehaviorProperties(limitsScrolls: true)
        let p2 = ScrollTargetBehaviorProperties(limitsScrolls: true)
        let p3 = ScrollTargetBehaviorProperties(limitsScrolls: false)

        #expect(p1 == p2)
        #expect(p1 != p3)
    }

    @Test("PagingScrollTargetBehavior paging calculation")
    func testPagingScrollTargetBehavior() {
        let behavior = PagingScrollTargetBehavior.paging
        var target = ScrollTarget()
        target.rect = CGRect(x: 120, y: 350, width: 100, height: 100)

        let context = ScrollTargetBehaviorContext(
            originalTarget: target,
            velocity: CGVector(dx: 0, dy: 10),
            contentSize: CGSize(width: 1000, height: 2000),
            containerSize: CGSize(width: 100, height: 200),
            axes: [.vertical]
        )

        behavior.updateTarget(&target, context: context)
        // 350 / 200 = 1.75 -> rounded is 2 * 200 = 400
        #expect(target.rect.origin.y == 400)
    }

    @Test
    func pagingUsesMutatedContainerSizeAndPreservesTargetMetrics() {
        var context = ScrollTargetBehaviorContext(axes: [.horizontal])
        context.containerSize.width = 80
        context.velocity.dx = -3
        var target = ScrollTarget(rect: CGRect(x: 129, y: 37, width: 30, height: 40),
                                  velocity: context.velocity)
        PagingScrollTargetBehavior().updateTarget(&target, context: context)
        #expect(target.rect == CGRect(x: 160, y: 37, width: 30, height: 40))
        #expect(target.velocity == CGVector(dx: -3, dy: 0))
    }

    @Test("ViewAlignedScrollTargetBehavior limit behaviors")
    func testViewAlignedScrollTargetBehavior() {
        let auto = ViewAlignedScrollTargetBehavior.viewAligned
        #expect(auto.limitBehavior == .automatic)

        let always = ViewAlignedScrollTargetBehavior.viewAligned(limitBehavior: .always)
        #expect(always.limitBehavior == .always)

        let byFew = ViewAlignedScrollTargetBehavior.viewAligned(limitBehavior: .alwaysByFew)
        #expect(byFew.limitBehavior == .alwaysByFew)

        let byOne = ViewAlignedScrollTargetBehavior.viewAligned(limitBehavior: .alwaysByOne)
        #expect(byOne.limitBehavior == .alwaysByOne)

        let never = ViewAlignedScrollTargetBehavior.viewAligned(limitBehavior: .never)
        #expect(never.limitBehavior == .never)
    }

    @Test("AnyScrollTargetBehavior type-erasure and View modifier")
    @MainActor
    func testAnyScrollTargetBehavior() {
        let erased = AnyScrollTargetBehavior(.paging)
        var target = ScrollTarget()
        target.rect = CGRect(x: 0, y: 150, width: 100, height: 100)

        let context = ScrollTargetBehaviorContext(
            originalTarget: target,
            velocity: .zero,
            contentSize: CGSize(width: 500, height: 1000),
            containerSize: CGSize(width: 100, height: 100),
            axes: [.vertical]
        )

        erased.updateTarget(&target, context: context)
        #expect(target.rect.origin.y == 200)

        let props = erased.properties(context: ScrollTargetBehaviorPropertiesContext())
        #expect(props == ScrollTargetBehaviorProperties())

        let view = ScrollView {
            Text("Content")
        }.scrollTargetBehavior(.paging)

        #expect(view != nil)
    }
}
