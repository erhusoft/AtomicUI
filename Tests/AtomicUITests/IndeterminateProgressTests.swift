import Testing
import Foundation
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor
private func items(_ hosting: NSHostingView<some View>) -> [DisplayListItem] {
    guard let output = hosting.currentDisplayListOutput,
          let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
    return list.items
}

@MainActor
private func angles(_ hosting: NSHostingView<some View>) -> [Double] {
    items(hosting).compactMap {
        if case .beginTransform(let transform)? = $0.content { return transform.angle } else { return nil }
    }
}

private func isAccent(_ item: DisplayListItem) -> Bool {
    switch item.content {
    case let .capsule(r, g, b, _)?, let .roundedRect(_, r, g, b, _)?, let .fillRect(r, g, b, _)?,
         let .path(_, r, g, b, _, false, _, _)?:
        return r == Color.accentColor.red && g == Color.accentColor.green && b == Color.accentColor.blue
    default:
        return false
    }
}

@Suite(.serialized) struct IndeterminateProgressTests {
    /// Nothing asks for a redraw: the spinner has to turn by itself.
    @MainActor
    @Test(.timeLimit(.minutes(1))) func theDefaultIndeterminateProgressIsATurningSpinner() async throws {
        let hosting = NSHostingView(rootView: ProgressView())
        hosting.frame = NSRect(x: 0, y: 0, width: 100, height: 60)
        hosting.layout()
        let first = angles(hosting)
        #expect(first.count == 1)
        while angles(hosting) == first {
            try await Task.sleep(for: .milliseconds(10))
        }
    }

    @MainActor
    @Test(.timeLimit(.minutes(1))) func theLinearIndeterminateBarMoves() async throws {
        let hosting = NSHostingView(rootView: ProgressView().progressViewStyle(.linear).frame(width: 200))
        hosting.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        hosting.layout()
        func segment() -> Double? { items(hosting).first(where: isAccent)?.frame.x }
        let first = segment()
        #expect(first != nil)
        while segment() == first {
            try await Task.sleep(for: .milliseconds(10))
        }
        #expect((segment() ?? -1) >= 0)
    }

    @MainActor
    @Test func aDeterminateProgressIsAStillBar() {
        let hosting = NSHostingView(rootView: ProgressView(value: 0.5).frame(width: 200))
        hosting.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        hosting.layout()
        #expect(angles(hosting).isEmpty)
        let bar = items(hosting).first(where: isAccent)
        #expect(bar?.size.width == 100)
    }
}
