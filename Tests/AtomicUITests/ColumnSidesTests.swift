#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// The sides of a column are those of what is in it, as in SwiftUI of macOS 15.8.3 [O: AtomicUI/Probes, `random-layout`].
@Suite(.serialized) @MainActor
struct ColumnSidesTests {
    /// A column whose row begins with a spacer leaves no space to what is before it: the two halves are equal.
    @Test func aColumnThatBeginsWithASpacerAsksForNoSpaceBefore() throws {
        let screen = Screen(HStack(alignment: .bottom) {
            HStack(spacing: 12) { Color.red; VStack { Spacer() }; Divider() }
            VStack(alignment: .leading) { ForEach(0..<1, id: \.self) { _ in HStack(spacing: 12) { Spacer(); Divider() }.background(Color.clear) } }
        }, width: 200, height: 150)
        let lines = screen.hosting.presentedItems.filter { $0.size.width == 1 && $0.size.height > 100 }.map { Double($0.frame.x) }.sorted()
        #expect(lines.first == 99, "\(lines)")
    }
}
#endif
