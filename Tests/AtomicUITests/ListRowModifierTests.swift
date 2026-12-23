#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Rows: View {
    var body: some View {
        List {
            Text("plain")
            Text("tinted").listRowBackground(Color(red: 1, green: 0, blue: 0))
            Text("wide").listRowInsets(EdgeInsets(top: 0, leading: 40, bottom: 0, trailing: 0))
        }
    }
}

@MainActor
private func redFills<V: View>(_ screen: Screen<V>) -> [(x: Double, y: Double, width: Double, height: Double)] {
    screen.hosting.presentedItems.compactMap { item in
        guard case let .fillRect(red, green, blue, _)? = item.content, red > 0.99, green < 0.01, blue < 0.01 else {
            return nil
        }
        return (Double(item.frame.x), Double(item.frame.y), Double(item.size.width), Double(item.size.height))
    }
}

@MainActor @Suite(.serialized) struct ListRowModifierTests {
    @Test func aRowBackgroundFillsItsRowOnly() throws {
        let screen = Screen(Rows(), width: 300, height: 200)
        let fills = redFills(screen)
        #expect(fills.count == 1)
        let fill = try #require(fills.first)
        let tinted = try #require(screen.texts.first { $0.string == "tinted" })
        let plain = try #require(screen.texts.first { $0.string == "plain" })
        #expect(fill.y <= tinted.y && tinted.y < fill.y + fill.height)
        #expect(!(fill.y <= plain.y && plain.y < fill.y + fill.height))
        // It reaches across the row, past the text.
        #expect(fill.width > 200)
    }

    @Test func rowInsetsReplaceTheDefaultPadding() throws {
        let screen = Screen(Rows(), width: 300, height: 200)
        let plain = try #require(screen.texts.first { $0.string == "plain" })
        let wide = try #require(screen.texts.first { $0.string == "wide" })
        #expect(wide.x - plain.x == 40)
    }

    @Test func aBadgeShowsAtTheTrailingEndOfItsRow() throws {
        let list = List {
            Text("Inbox").badge(3)
            Text("Sent").badge(0)
            Text("Drafts").badge("new")
        }
        let screen = Screen(list, width: 300, height: 200)
        let inbox = try #require(screen.texts.first { $0.string == "Inbox" })
        let count = try #require(screen.texts.first { $0.string == "3" })
        #expect(count.x > 200 && abs(count.y - inbox.y) < 4, "\(count) \(inbox)")
        // A badge of zero shows nothing.
        #expect(!screen.strings.contains("0"))
        #expect(screen.strings.contains("new"))
    }

    @Test func outsideAListTheyChangeNothing() {
        let screen = Screen(Text("alone").listRowBackground(Color(red: 1, green: 0, blue: 0)).listRowInsets(EdgeInsets())
            .badge(5))
        #expect(redFills(screen).isEmpty)
        #expect(screen.strings == ["alone"])
    }
}
#endif
