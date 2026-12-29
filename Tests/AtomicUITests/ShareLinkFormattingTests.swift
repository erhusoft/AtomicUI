import Foundation
import Testing
@testable import AtomicUI

@Suite struct ShareLinkFormattingTests {
    private struct CustomItem: CustomStringConvertible {
        let description: String
    }

    @Test func clipboardStringJoinsMultipleItemsWithNewlines() {
        let content = _SharedText(items: ["first", "second", "third"])
        #expect(content.clipboardString == "first\nsecond\nthird")
        #expect(_SharedText(items: []).clipboardString == nil)
    }

    @Test func sharedFormatSupportsAttributedStringsArraysAndCustomStringConvertible() {
        let attr = _WindowsShareFormat.shared(of: AttributedString("hello"), subject: "S", message: "M")
        #expect(attr.items == ["hello"])
        #expect(attr.subject == "S" && attr.message == "M")

        let urls = [URL(string: "https://example.com/a")!, URL(string: "https://example.com/b")!]
        let multiURL = _WindowsShareFormat.shared(of: urls, subject: nil, message: nil)
        #expect(multiURL.items == ["https://example.com/a", "https://example.com/b"])
        #expect(multiURL.open == "https://example.com/a")
        #expect(multiURL.clipboardString == "https://example.com/a\nhttps://example.com/b")

        let custom = _WindowsShareFormat.shared(of: CustomItem(description: "node-42"), subject: nil, message: nil)
        #expect(custom.items == ["node-42"])
    }
}
