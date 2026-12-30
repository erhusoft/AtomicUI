import Testing
import AtomicGraph
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct Loading: View {
    @State var title = "start"

    var body: some View {
        VStack {
            Text(title)
        }
        .task {
            try? await Task.sleep(for: .milliseconds(20))
            title = "loaded"
        }
    }
}

@Suite(.serialized) @MainActor
 struct LifecycleHostingTests {
    /// Nothing asks for a redraw here: what the task writes has to reach the screen by itself.
    @MainActor
    @Test(.timeLimit(.minutes(1))) func whatATaskWritesIsDrawn() async throws {
        let hosting = NSHostingView(rootView: Loading())
        hosting.layout()
        func texts() -> [String] {
            guard let output = hosting.currentDisplayListOutput,
                  let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
            return list.items.compactMap {
                if case let .text(string, _, _, _, _, _, _, _, _)? = $0.content { return string } else { return nil }
            }
        }
        #expect(texts() == ["start"])
        while texts() != ["loaded"] {
            try await Task.sleep(for: .milliseconds(10))
        }
    }
}
