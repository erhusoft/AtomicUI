import Testing
import Foundation
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

private final class Opened: @unchecked Sendable {
    var byAction: [URL] = []
    var bySystem: [URL] = []
}

private let apple = URL(string: "https://www.apple.com")!

@Suite(.serialized) struct LinkOpeningTests {
    @MainActor
    private func withSystemOpener(_ opened: Opened, _ body: () throws -> Void) rethrows {
        let saved = _SystemURLOpener.open
        _SystemURLOpener.open = { opened.bySystem.append($0) }
        defer { _SystemURLOpener.open = saved }
        try body()
    }

    @MainActor
    @Test func clickingALinkAsksTheOpenURLActionOfItsEnvironment() throws {
        let opened = Opened()
        try withSystemOpener(opened) {
            let screen = Screen(Link("Apple", destination: apple)
                .environment(\.openURL, OpenURLAction { opened.byAction.append($0); return .handled }))
            try screen.click("Apple")
        }
        #expect(opened.byAction == [apple])
        #expect(opened.bySystem.isEmpty)
    }

    @MainActor
    @Test func theSystemOpensTheURLByDefault() throws {
        let opened = Opened()
        try withSystemOpener(opened) {
            let screen = Screen(Link("Apple", destination: apple))
            try screen.click("Apple")
        }
        #expect(opened.bySystem == [apple])
    }

    @MainActor
    @Test func anActionCanSendTheSystemAnotherURL() throws {
        let opened = Opened()
        let other = URL(string: "https://example.com")!
        try withSystemOpener(opened) {
            let screen = Screen(Link(destination: apple) { Text("Otro") }
                .environment(\.openURL, OpenURLAction { _ in .systemAction(other) }))
            try screen.click("Otro")
        }
        #expect(opened.bySystem == [other])
    }

    @MainActor
    @Test func aLinkIsDrawnInTheAccentColor() {
        let screen = Screen(Link("Apple", destination: apple))
        let item = screen.hosting.presentedItems.first {
            if case .text("Apple", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        }
        guard case let .text(_, _, _, _, _, r, g, b, _)? = item?.content else {
            Issue.record("no text"); return
        }
        #expect(r == Color.accentColor.red && g == Color.accentColor.green && b == Color.accentColor.blue)
    }
}
