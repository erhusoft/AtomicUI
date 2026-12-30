import Testing
import AtomicGraph
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@Suite(.serialized)
@MainActor
struct HostingViewportTests {
    @MainActor
    @Test func theDrawingFollowsTheSizeOfTheHostingView() throws {
        let hosting = NSHostingView(rootView: HStack { Text("a"); Spacer(); Text("b") })
        for width in [400.0, 640.0, 200.0] {
            hosting.frame = NSRect(x: 0, y: 0, width: width, height: 100)
            hosting.layout()
            let output = try #require(hosting.currentDisplayListOutput)
            let items = try #require(hosting.graphHost?.readWeakRootOutput(output)).items
            #expect(items.map { $0.frame.x + $0.size.width }.max() == CGFloat(width))
        }
    }
}
