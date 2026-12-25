#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
import AtomicKit
@_spi(Host) @testable import AtomicUI

/// What SwiftUI says on the Mac [O: small app with two windows]: the phase follows whether the window is on the screen,
/// in the Dock or hidden, and nothing else.
@MainActor @Suite(.serialized) struct ScenePhaseTests {
    private final class Heard { var lines: [String] = [] }

    private struct Leaf: View {
        let heard: Heard
        @Environment(\.scenePhase) private var phase

        var body: some View {
            Color.red.frame(width: 60, height: 40)
                .onAppear { heard.lines.append("appears") }
                .onDisappear { heard.lines.append("goes") }
                .onChange(of: phase) { heard.lines.append("\($0) to \($1)") }
        }
    }

    private func wait(for heard: Heard, _ expected: [String]) async throws {
        for _ in 0..<100 where heard.lines != expected { try await Task.sleep(for: .milliseconds(20)) }
        #expect(heard.lines == expected)
    }

    @Test func aWindowTellsItsPhaseToItsViews() async throws {
        let heard = Heard()
        let entry = try #require(Window("Phase", id: "phase") { Leaf(heard: heard) }._sceneEntries().first)
        let made = try #require(entry.makeWindow())
        let window = made.window.ensureNativeAppKitWindow()
        #expect(made.source.phase == .background)
        window.orderFront(nil)
        try await wait(for: heard, ["appears", "background to active"])
        window.orderOut(nil)
        try await wait(for: heard, ["appears", "background to active", "active to background"])
        window.orderFront(nil)
        try await wait(for: heard, ["appears", "background to active", "active to background", "background to active"])
        // The views of a window that closes are not told.
        window.isReleasedWhenClosed = false
        window.close()
        try await Task.sleep(for: .milliseconds(100))
        #expect(made.source.phase == .active)
        #expect(heard.lines.count == 4)
    }

    @Test func whatIsNotInASceneIsInTheBackground() {
        #expect(EnvironmentValues().scenePhase == .background)
    }
}
#endif
