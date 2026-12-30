#if canImport(AppKit)
import Testing
import Foundation
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif
import AtomicCore
@testable import AtomicUI

@Suite("Document and FileDocument Protocols Tests")
@MainActor
struct DocumentProtocolsTests {

    struct PlainTextDoc: FileDocument {
        static var readableContentTypes: [UTType] { [.plainText] }
        var text: String

        init(text: String = "") {
            self.text = text
        }

        init(configuration: ReadConfiguration) throws {
            self.text = "read"
        }

        func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: Data(text.utf8))
        }
    }

    final class ReferenceDoc: ReferenceFileDocument, @unchecked Sendable {
        static var readableContentTypes: [UTType] { [.plainText] }
        var text: String

        init(text: String = "") {
            self.text = text
        }

        init(configuration: ReadConfiguration) throws {
            self.text = "reference-read"
        }

        func snapshot(contentType: UTType) throws -> String {
            text
        }

        func fileWrapper(snapshot: String, configuration: WriteConfiguration) throws -> FileWrapper {
            FileWrapper(regularFileWithContents: Data(snapshot.utf8))
        }
    }

    @Test("FileDocument protocols and configurations")
    func fileDocumentBasics() throws {
        let doc = PlainTextDoc(text: "Hello, World!")
        #expect(PlainTextDoc.readableContentTypes == [.plainText])
        #expect(PlainTextDoc.writableContentTypes == [.plainText])

        let fileWrapper = try doc.fileWrapper(configuration: FileDocumentWriteConfiguration())
        #expect(fileWrapper.isRegularFile)

        let readConfig = FileDocumentReadConfiguration(contentType: .plainText, file: fileWrapper)
        #expect(readConfig.contentType == .plainText)
        let readDoc = try PlainTextDoc(configuration: readConfig)
        #expect(readDoc.text == "read")

        let docConfig = FileDocumentConfiguration(document: doc, fileURL: nil)
        #expect(docConfig.document.text == "Hello, World!")
        #expect(docConfig.fileURL == nil)
    }

    @Test("ReferenceFileDocument and configurations")
    func referenceFileDocumentBasics() throws {
        let refDoc = ReferenceDoc(text: "Reference Text")
        #expect(ReferenceDoc.readableContentTypes == [.plainText])
        #expect(ReferenceDoc.writableContentTypes == [.plainText])

        let snapshot = try refDoc.snapshot(contentType: .plainText)
        #expect(snapshot == "Reference Text")

        let fileWrapper = try refDoc.fileWrapper(snapshot: snapshot, configuration: FileDocumentWriteConfiguration())
        #expect(fileWrapper.isRegularFile)

        let refConfig = ReferenceFileDocumentConfiguration(document: refDoc, fileURL: nil)
        #expect(refConfig.document.text == "Reference Text")
        #expect(refConfig.fileURL == nil)
    }

    @Test("DocumentConfiguration and DocumentBaseBox")
    func documentConfigurationAndBox() {
        struct Box: DocumentBaseBox {
            let id: String
        }
        let box = Box(id: "doc-1")
        #expect(box.id == "doc-1")

        let configuration = DocumentConfiguration(isEditable: true, fileURL: URL(fileURLWithPath: "/tmp/doc.txt"))
        #expect(configuration.isEditable)
        #expect(configuration.fileURL != nil)

        let launchActions = DefaultDocumentGroupLaunchActions()
        #expect(type(of: launchActions) == DefaultDocumentGroupLaunchActions.self)
    }

    @Test("DocumentLaunchView and DocumentLaunchGeometryProxy")
    func documentLaunchViewAndProxy() {
        var proxy = DocumentLaunchGeometryProxy(size: CGSize(width: 300, height: 200))
        #expect(proxy.size == CGSize(width: 300, height: 200))
        proxy.size.height = 240
        #expect(proxy.size == CGSize(width: 300, height: 240))

        let launchView = DocumentLaunchView { _ in
            Text("Launch Screen")
        }
        _ = type(of: launchView.body)
    }
}
#endif
