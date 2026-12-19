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

/// The gray of the macOS 26 progress pieces: the filled part, darker than the track, without the accent color.
private func isGray(_ item: DisplayListItem) -> Bool {
    switch item.content {
    case let .capsule(r, g, b, _)?, let .roundedRect(_, r, g, b, _)?, let .fillRect(r, g, b, _)?,
         let .path(_, r, g, b, _, false, _, _)?:
        return r == g && g == b && r > 0.6 && r < 0.78
    default:
        return false
    }
}

private func isSegmentGray(_ item: DisplayListItem) -> Bool {
    switch item.content {
    case let .capsule(r, g, b, _)?, let .roundedRect(_, r, g, b, _)?, let .fillRect(r, g, b, _)?,
         let .path(_, r, g, b, _, false, _, _)?:
        return r == g && g == b && r > 0.83 && r < 0.89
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
    @Test func aDeterminateProgressIsAStillBar() throws {
        let hosting = NSHostingView(rootView: ProgressView(value: 0.5).frame(width: 200))
        hosting.appearance = NSAppearance(named: .aqua)
        hosting.viewDidChangeEffectiveAppearance()
        hosting.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        hosting.layout()
        #expect(angles(hosting).isEmpty)
        let bar = try #require(items(hosting).first(where: isGray))
        #expect(bar.size.width > 85)
    }
}
