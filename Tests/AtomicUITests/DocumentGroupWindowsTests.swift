#if os(Windows)
import Testing
import Foundation
import WinSDK
import AtomicKit
@testable import AtomicUI

/// Whether the process has a desktop of its own: in a session of services its window station is a service one.
private enum DocumentDesktop {
    static var isPresent: Bool {
        var name = [WCHAR](repeating: 0, count: 128)
        var needed: DWORD = 0
        guard GetUserObjectInformationW(GetProcessWindowStation(), Int32(2) /* UOI_NAME */, &name,
                                        DWORD(MemoryLayout<WCHAR>.size * name.count), &needed) else { return false }
        let station = String(decoding: name.prefix(while: { $0 != 0 }), as: UTF16.self)
        return !station.hasPrefix("Service-")
    }
}

/// The documents of a `DocumentGroup` go through the controller of documents of AtomicKit, as on the Mac through that
/// of AppKit: a file opens in a window named as it, opening it again brings that window, a new document is untitled,
/// the window undoes with its document and closing it closes the document.
@MainActor @Suite(.serialized, .enabled(if: DocumentDesktop.isPresent)) struct DocumentGroupWindowsTests {
    struct Note: FileDocument {
        static var readableContentTypes: [UTType] { [.plainText] }
        var text: String

        init(text: String) { self.text = text }
        init(configuration: ReadConfiguration) throws {
            text = String(decoding: configuration.file.regularFileContents ?? Data(), as: UTF8.self)
        }
        func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: Data(text.utf8))
        }
    }

    @Test func aFileOpensInItsWindowAndANewDocumentIsUntitled() async throws {
        _DocumentController.reset()
        let group = DocumentGroup(newDocument: Note(text: "")) { file in Text(verbatim: file.document.text) }
        _ = try #require(group._entries().first).makeWindows()
        let controller = AtomicKit.NSDocumentController.shared
        try #require(controller is _DocumentController)
        defer {
            for document in controller.documents { document.close() }
            _DocumentController.reset()
        }

        let url = FileManager.default.temporaryDirectory.appendingPathComponent("atomicui-note.txt")
        try Data("hello".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }

        try await OpenDocumentAction()(at: url)
        let document = try #require(controller.document(for: url) as? _HostedDocument)
        let window = try #require(document.windowControllers.first?.window)
        #expect(window.title == "atomicui-note.txt")
        #expect(window.isVisible)
        #expect(window.undoManager === document.undoManager)
        #expect((document.open as? _OpenValue<Note>)?.document.text == "hello")

        let count = controller.documents.count
        try await OpenDocumentAction()(at: url)
        #expect(controller.documents.count == count, "the file that is open is not opened twice")

        NewDocumentAction()()
        let untitled = controller.documents.compactMap { $0 as? _HostedDocument }.filter { $0.fileURL == nil }
        #expect(!untitled.isEmpty)
        #expect(untitled.allSatisfy { $0.windowControllers.first?.window?.title.hasPrefix("Untitled") == true })

        window.close()
        #expect(controller.document(for: url) == nil, "closing its window closes the document")
    }
}
#endif
