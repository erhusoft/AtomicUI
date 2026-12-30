#if canImport(AppKit)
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

@Suite(.serialized) @MainActor
 struct LinkOpeningTests {
    @MainActor
    private func withSystemOpener(_ opened: Opened, _ body: () throws -> Void) rethrows {
        let saved = _SystemURLOpener.open
        _SystemURLOpener.open = { opened.bySystem.append($0); return true }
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

    private struct Opener: View {
        let taken: (Bool) -> Void
        @Environment(\.openURL) private var openURL

        var body: some View {
            Button("Open") { openURL(apple) }
            Button("Ask") { openURL(apple, completion: taken) }
        }
    }

    @MainActor
    @Test func aViewOpensAURLWithItsEnvironment() throws {
        let opened = Opened()
        var answers: [Bool] = []
        try withSystemOpener(opened) {
            let screen = Screen(VStack { Opener { answers.append($0) } })
            try screen.click("Open")
            #expect(opened.bySystem == [apple])
            try screen.click("Ask")
            #expect(opened.bySystem == [apple, apple])
            for result in [OpenURLAction.Result.handled, .discarded] {
                let screen = Screen(VStack { Opener { answers.append($0) } }
                    .environment(\.openURL, OpenURLAction { _ in result }))
                try screen.click("Ask")
            }
        }
        #expect(opened.bySystem.count == 2)
        #expect(answers == [true, true, false])
    }

    @MainActor
    @Test func aLinkIsDrawnInTheLinkColor() {
        let screen = Screen(Link("Apple", destination: apple))
        let item = screen.hosting.presentedItems.first {
            if case .text("Apple", _, _, _, _, _, _, _, _)? = $0.content { return true } else { return false }
        }
        guard case let .text(_, _, _, _, _, r, g, b, _)? = item?.content else {
            Issue.record("no text"); return
        }
        #expect(r == 0 && abs(g - 104.0 / 255.0) < 0.01 && abs(b - 218.0 / 255.0) < 0.01)
    }
}
#endif
