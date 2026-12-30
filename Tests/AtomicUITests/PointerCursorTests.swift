#if canImport(AppKit)
import Foundation
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

@MainActor @Suite(.serialized) struct PointerCursorTests {
    @Test func cursorsFollowVisibleRegions() throws {
        let screen = Screen(VStack {
            TextField("Input", text: .constant(""))
            Link("Website", destination: URL(string: "https://example.com")!)
            Text("Handle")._pointerCursor(.resizeUpDown)
            Text("Plain")
        }, width: 240, height: 220)
        let host = try #require(screen.hosting.graphHost)
        for (label, cursor): (String, _PointerCursor) in [
            ("Input", .iBeam), ("Website", .pointingHand), ("Handle", .resizeUpDown), ("Plain", .arrow)
        ] {
            let text = try #require(screen.texts.first { $0.string == label })
            #expect(host.cursor(at: LayoutPoint(x: text.x + 2, y: text.y + 2)) == cursor)
        }
        #expect(host.cursor(at: LayoutPoint(x: -1, y: -1)) == .arrow)
    }
}
#endif
