import Testing
import Foundation
import class AtomicKit.NSPasteboard
import class AtomicKit.NSPasteboardItem
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

/// What another app drags reaches the views with every type its pasteboard has, and not only its text.
@Suite @MainActor struct DragFromOtherAppsTests {
    @Test func aFileAndItsNameReachTheViewsWithTheirTypes() async throws {
        let board = NSPasteboard.withUniqueName()
        let file = URL(fileURLWithPath: "/tmp/dragged file.txt")
        let item = NSPasteboardItem()
        _ = item.setData(Data(file.absoluteString.utf8), forType: .fileURL)
        _ = item.setString("dragged file.txt", forType: .string)
        #expect(board.writeObjects([item]))
        let providers = itemProviders(of: dragPayload(from: board))
        let provider = try #require(providers.first)
        #expect(providers.count == 1)
        #expect(provider.registeredTypeIdentifiers == ["public.file-url", "public.utf8-plain-text"])
        let data: Data? = await withCheckedContinuation { continuation in
            _ = provider.loadDataRepresentation(forTypeIdentifier: "public.file-url") { data, _ in
                continuation.resume(returning: data)
            }
        }
        #expect(data.map { String(decoding: $0, as: UTF8.self) } == file.absoluteString)
    }
}
