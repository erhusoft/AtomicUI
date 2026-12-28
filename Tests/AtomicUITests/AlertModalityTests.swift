#if os(macOS)
import Testing
@_spi(Host) @testable import AtomicUI

private struct ModalExample: View {
    let log: ModalLog
    @State private var showing = false
    var body: some View {
        VStack {
            ScrollView {
                Button("Open alert") { showing = true }
                    .alert("Confirm", isPresented: $showing) {
                        Button("OK") { log.confirmed += 1 }
                    }
            }
            .frame(width: 120, height: 50)
            Button("Background") { log.background += 1 }
                .keyboardShortcut("b")
            Spacer()
        }
    }
}

private final class ModalLog: @unchecked Sendable {
    var background = 0
    var confirmed = 0
}

@Suite @MainActor struct AlertModalityTests {
    @Test func alertBlocksBackgroundUntilDismissed() throws {
        let log = ModalLog()
        let stage = Stage(ModalExample(log: log), width: 700, height: 450)
        defer { stage.close() }
        let background = try #require(stage.hosting.presentedItems.last {
            if case .text("Background", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        })
        let x = background.frame.x + background.size.width / 2
        let y = background.frame.y + background.size.height / 2
        try stage.click("Open alert")
        try stage.click(x: x, y: y)
        #expect(log.background == 0)
        try stage.click("OK")
        #expect(log.confirmed == 1)
        try stage.click(x: x, y: y)
        #expect(log.background == 1)
    }

}
#endif
