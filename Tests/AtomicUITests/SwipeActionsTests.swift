#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class SwipeLog: @unchecked Sendable { var ran: [String] = [] }

private struct Mail: View {
    let log: SwipeLog

    var body: some View {
        List {
            ForEach(1...30, id: \.self) { number in
                Text("mail \(number)")
                    .swipeActions(edge: .trailing) {
                        Button("Delete \(number)", role: .destructive) { log.ran.append("delete \(number)") }
                    }
                    .swipeActions(edge: .leading) {
                        Button("Pin \(number)") { log.ran.append("pin \(number)") }
                    }
            }
        }
    }
}

@MainActor @Suite(.serialized) struct SwipeActionsTests {
    @Test func theActionsStayHiddenUntilTheRowIsSwiped() throws {
        let screen = Screen(Mail(log: SwipeLog()), width: 300, height: 200)
        #expect(screen.strings.contains("mail 1"))
        #expect(!screen.strings.contains { $0.hasPrefix("Delete") || $0.hasPrefix("Pin") })
    }

    @Test func swipingLeftShowsTheTrailingActionsAndOneRuns() throws {
        let log = SwipeLog()
        let screen = Screen(Mail(log: log), width: 300, height: 200)
        let before = try #require(screen.texts.first { $0.string == "mail 2" })
        screen.scroll(x: -200, at: (150, before.y + 4))
        // The row moves aside; part of it goes out of the list's clip, so its position is read from what is drawn.
        let after = try #require(screen.hosting.presentedItems.first {
            if case .text("mail 2", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        })
        #expect(after.frame.x == CGFloat(before.x - _SwipeRow<EmptyView>.actionWidth))
        #expect(screen.strings.contains("Delete 2"))
        #expect(!screen.strings.contains("Delete 1"))
        try screen.click("Delete 2")
        #expect(log.ran == ["delete 2"])
    }

    @Test func swipingRightShowsTheLeadingActions() throws {
        let screen = Screen(Mail(log: SwipeLog()), width: 300, height: 200)
        let row = try #require(screen.texts.first { $0.string == "mail 3" })
        screen.scroll(x: 200, at: (150, row.y + 4))
        #expect(screen.strings.contains("Pin 3"))
        #expect(!screen.strings.contains("Delete 3"))
    }

    @Test func scrollingUpAndDownStillScrollsTheList() throws {
        let screen = Screen(Mail(log: SwipeLog()), width: 300, height: 200)
        let row = try #require(screen.texts.first { $0.string == "mail 2" })
        screen.scroll(y: -10_000, at: (150, row.y + 4))
        #expect(screen.strings.contains("mail 30") && !screen.strings.contains("mail 1"))
    }
}
#endif
