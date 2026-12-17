#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Found: @unchecked Sendable {
    var action: RefreshAction?
    var refreshed = 0
}

private struct Reader: View {
    @Environment(\.refresh) private var refresh
    let found: Found

    var body: some View {
        found.action = refresh
        return Text(refresh == nil ? "no refresh" : "can refresh")
    }
}

@MainActor @Suite(.serialized) struct RefreshableTests {
    @Test func withoutRefreshableThereIsNoAction() {
        let found = Found()
        #expect(Screen(Reader(found: found)).strings == ["no refresh"])
        #expect(found.action == nil)
    }

    @Test func refreshableGivesTheViewsWithinAnActionThatRunsIt() async throws {
        let found = Found()
        let screen = Screen(Reader(found: found).refreshable { found.refreshed += 1 })
        #expect(screen.strings == ["can refresh"])
        let action = try #require(found.action)
        await action()
        await action()
        #expect(found.refreshed == 2)
    }
}
#endif
