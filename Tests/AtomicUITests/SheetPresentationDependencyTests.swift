#if os(macOS)
import Testing
@testable import AtomicUI

/// Verifies that presenting a sheet via `.sheet(isPresented: $flag)` does not re-evaluate the parent view's body when
/// the parent only passes `$flag` and never reads `flag` directly, matching SwiftUI macOS 15.8.3
/// [O: AtomicUI/Probes, `restaurant`, native/restaurant.txt:9].
@MainActor @Suite(.serialized) struct SheetPresentationDependencyTests {
    private final class Tally {
        var parentBodies = 0
        var sheetBodies = 0
        var open: (() -> Void)?
    }

    private struct HostView: View {
        @State private var showSheet = false
        let tally: Tally

        var body: some View {
            tally.parentBodies += 1
            return Text("parent")
                .sheet(isPresented: $showSheet) {
                    SheetBody(tally: tally)
                }
                .onAppear {
                    tally.open = { showSheet = true }
                }
        }
    }

    private struct SheetBody: View {
        let tally: Tally

        var body: some View {
            tally.sheetBodies += 1
            return Text("sheet").frame(width: 100, height: 60)
        }
    }

    @Test func openingSheetDoesNotReevaluateParentBody() throws {
        let tally = Tally()
        let screen = Screen(HostView(tally: tally), width: 200, height: 150)
        screen.settle()
        #expect(tally.parentBodies == 1)
        #expect(tally.sheetBodies == 0)

        let open = try #require(tally.open)
        open()
        screen.settle()
        #expect(tally.sheetBodies == 1)
        #expect(tally.parentBodies == 1)
    }

    private final class RedrawLog {
        var order: [String] = []
    }

    private final class SharedValue: ObservableObject {
        @Published var count = 0
    }

    private struct TrackedHost: View {
        let name: String
        @ObservedObject var model: SharedValue
        let log: RedrawLog

        var body: some View {
            log.order.append("\(name)-\(model.count)")
            return Text("\(name) \(model.count)")
        }
    }

    @Test func hostingViewsRedrawInCreationOrder() async throws {
        let log = RedrawLog()
        let firstModel = SharedValue()
        let secondModel = SharedValue()
        let first = Stage(TrackedHost(name: "first", model: firstModel, log: log))
        let second = Stage(TrackedHost(name: "second", model: secondModel, log: log))
        defer {
            first.close()
            second.close()
        }
        log.order.removeAll()
        // Dirty the later hosting view first, then the earlier one in the same turn, and let async redraws drain
        // without forcing layout on either window manually.
        secondModel.count = 1
        firstModel.count = 1
        for _ in 0..<50 where log.order.count < 2 {
            try await Task.sleep(for: .milliseconds(10))
        }
        // Matches SwiftUI macOS 15.8.3 [O: AtomicUI/Probes, `restaurant`, native/restaurant.txt:12].
        #expect(log.order == ["first-1", "second-1"])
    }

    @Test func toolbarRenderPassDoesNotReenterOwningWindowRenderPass() {
        struct ToolbarTriggerView: View {
            @State private var tick = 0

            var body: some View {
                Text("Tick \(tick)")
                    .frame(width: 240, height: 120)
                    .toolbar {
                        ToolbarItem(placement: .primaryAction) {
                            Text("Action \(tick)")
                                .onAppear {
                                    if tick < 2 { tick += 1 }
                                }
                        }
                    }
            }
        }

        let stage = Stage(ToolbarTriggerView(), width: 240, height: 120, isShown: true)
        defer { stage.window.close() }
        stage.settle()
        stage.hosting.display()
        #expect(!stage.hosting.presentedItems.isEmpty)
    }
}
#endif
