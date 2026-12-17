#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

private struct Shouting: ButtonStyle {
    func makeBody(configuration: ButtonStyleConfiguration) -> some View {
        VStack {
            Text("styled")
            configuration.label
        }
    }
}

private struct Styles: View {
    let log: Log

    var body: some View {
        VStack(spacing: 10) {
            Button("default") { log.events.append("default") }
            Button("plain") { log.events.append("plain") }
                .buttonStyle(.plain)
            Button("prominent") { log.events.append("prominent") }
                .buttonStyle(.borderedProminent)
            VStack {
                Button("own") { log.events.append("own") }
            }
            .buttonStyle(Shouting())
        }
    }
}

@MainActor @Suite(.serialized) struct ButtonStyleTests {
    /// The boxes drawn around a text: their left and top edges are before it, and they are not the whole window.
    private func boxes<V: View>(around string: String, in screen: Screen<V>) throws -> [CGRect] {
        let text = try #require(screen.texts.first { $0.string == string })
        return screen.hosting.presentedItems.compactMap { item in
            switch item.content {
            case .hitRegion?, .text?, nil:
                return nil
            default:
                let box = CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
                let isAround = box.contains(CGPoint(x: text.x + 1, y: text.y + 1)) && box.minX < text.x && box.height < 40
                return isAround ? box : nil
            }
        }
    }

    @Test func aButtonHasAFrameUnlessItsStyleSaysOtherwise() throws {
        let screen = Screen(Styles(log: Log()), width: 240, height: 240)
        #expect(try !boxes(around: "default", in: screen).isEmpty)
        #expect(try boxes(around: "plain", in: screen).isEmpty)
        #expect(try !boxes(around: "prominent", in: screen).isEmpty)
    }

    @Test func aStyleOfItsOwnDrawsTheButton() throws {
        let log = Log()
        let screen = Screen(Styles(log: log), width: 240, height: 240)
        #expect(screen.strings.contains("styled"))
        try screen.click("styled")
        #expect(log.events == ["own"])
    }

    @Test func theWholeFrameOfAButtonPressesIt() throws {
        let log = Log()
        let screen = Screen(Styles(log: log), width: 240, height: 240)
        let box = try #require(try boxes(around: "default", in: screen).first)
        screen.click(x: box.minX + 2, y: box.minY + 2)
        #expect(log.events == ["default"])
    }
}
#endif
