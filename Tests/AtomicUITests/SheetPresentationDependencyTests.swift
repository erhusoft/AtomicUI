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
}
#endif
