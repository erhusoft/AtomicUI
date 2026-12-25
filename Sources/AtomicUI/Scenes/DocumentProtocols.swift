import Foundation
import struct AtomicGraphics.CGSize
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#else
public struct UTType: Equatable, Hashable, Sendable {
    public var identifier: String

    public init(_ identifier: String) {
        self.identifier = identifier
    }

    public static let plainText = UTType("public.plain-text")
    public static let utf8PlainText = UTType("public.utf8-plain-text")
    public static let data = UTType("public.data")
    public static let item = UTType("public.item")
    public static let folder = UTType("public.folder")
    public static let text = UTType("public.text")
    public static let image = UTType("public.image")
    public static let png = UTType("public.png")
    public static let jpeg = UTType("public.jpeg")
    public static let pdf = UTType("com.adobe.pdf")
    public static let json = UTType("public.json")
    public static let url = UTType("public.url")
    public static let fileURL = UTType("public.file-url")
}
#endif

#if !canImport(Darwin)
public final class FileWrapper: @unchecked Sendable {
    /// What the file has.
    public let regularFileContents: Data?
    public var preferredFilename: String?

    public init() { regularFileContents = nil }
    public init(regularFileWithContents contents: Data) { regularFileContents = contents }
}
#endif
import AtomicCore

// MARK: - DocumentBaseBox Protocol

/// Internal or base box representation for documents (`SwiftUI.DocumentBaseBox`).
public protocol DocumentBaseBox: Sendable {}

// MARK: - FileDocument Read & Write Configurations

/// Configuration passed when reading a file document (`SwiftUI.FileDocumentReadConfiguration`).
public struct FileDocumentReadConfiguration: @unchecked Sendable {
    public let contentType: UTType
    public let file: FileWrapper

    public init(contentType: UTType, file: FileWrapper) {
        self.contentType = contentType
        self.file = file
    }
}

/// Configuration passed when writing a file document (`SwiftUI.FileDocumentWriteConfiguration`).
public struct FileDocumentWriteConfiguration: @unchecked Sendable {
    public let contentType: UTType
    public let existingFile: FileWrapper?

    public init(contentType: UTType = .data, existingFile: FileWrapper? = nil) {
        self.contentType = contentType
        self.existingFile = existingFile
    }
}

// MARK: - FileDocument Protocol

/// A document type that serializes its contents to and from a file (`SwiftUI.FileDocument`).
public protocol FileDocument {
    typealias ReadConfiguration = FileDocumentReadConfiguration
    typealias WriteConfiguration = FileDocumentWriteConfiguration

    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }

    init(configuration: ReadConfiguration) throws
    func fileWrapper(configuration: WriteConfiguration) throws -> FileWrapper
}

public extension FileDocument {
    static var writableContentTypes: [UTType] {
        readableContentTypes
    }
}

// MARK: - ReferenceFileDocument Protocol

/// A reference-type document that serializes its contents to and from a file (`SwiftUI.ReferenceFileDocument`).
public protocol ReferenceFileDocument: AnyObject, Sendable {
    typealias ReadConfiguration = FileDocumentReadConfiguration
    typealias WriteConfiguration = FileDocumentWriteConfiguration

    associatedtype Snapshot: Sendable

    static var readableContentTypes: [UTType] { get }
    static var writableContentTypes: [UTType] { get }

    init(configuration: ReadConfiguration) throws
    func snapshot(contentType: UTType) throws -> Snapshot
    func fileWrapper(snapshot: Snapshot, configuration: WriteConfiguration) throws -> FileWrapper
}

public extension ReferenceFileDocument {
    static var writableContentTypes: [UTType] {
        readableContentTypes
    }
}

// MARK: - FileDocumentConfiguration & ReferenceFileDocumentConfiguration

/// The configuration of a file document instance (`SwiftUI.FileDocumentConfiguration`).
public struct FileDocumentConfiguration<Document: FileDocument> {
    /// The document, that `$document` changes.
    @Binding public var document: Document
    public var fileURL: URL?
    public var isEditable: Bool

    public init(document: Document, fileURL: URL? = nil) {
        self.init(document: .constant(document), fileURL: fileURL, isEditable: false)
    }

    init(document: Binding<Document>, fileURL: URL?, isEditable: Bool) {
        _document = document
        self.fileURL = fileURL
        self.isEditable = isEditable
    }
}

/// The configuration of a reference file document instance (`SwiftUI.ReferenceFileDocumentConfiguration`).
public struct ReferenceFileDocumentConfiguration<Document: ReferenceFileDocument> {
    /// The document, whose properties `$document` binds.
    @ObservedObject public var document: Document
    public var fileURL: URL?
    public var isEditable: Bool

    public init(document: Document, fileURL: URL? = nil, isEditable: Bool = true) {
        _document = ObservedObject(wrappedValue: document)
        self.fileURL = fileURL
        self.isEditable = isEditable
    }
}

// MARK: - DocumentConfiguration

/// The document of a window (`SwiftUI.DocumentConfiguration`).
public struct DocumentConfiguration {
    public let isEditable: Bool
    public let fileURL: URL?
}

// MARK: - DefaultDocumentGroupLaunchActions

/// Default launch actions for a DocumentGroup (`SwiftUI.DefaultDocumentGroupLaunchActions`).
public struct DefaultDocumentGroupLaunchActions: Sendable {
    public init() {}
}

// MARK: - DocumentLaunchGeometryProxy

/// Geometry proxy for the document launch scene/view (`SwiftUI.DocumentLaunchGeometryProxy`).
public struct DocumentLaunchGeometryProxy: Sendable, Equatable {
    private var graphicsSize: AtomicGraphics.CGSize

    public var size: AtomicGraphics.CGSize.PlatformValue {
        get { graphicsSize.platformValue }
        set { graphicsSize = .init(platformValue: newValue) }
    }

    public init(size: AtomicGraphics.CGSize.PlatformValue = .zero) {
        graphicsSize = .init(platformValue: size)
    }
}

// MARK: - DocumentLaunchView

/// A view presented at document launch (`SwiftUI.DocumentLaunchView`).
public struct DocumentLaunchView<Content: View>: _RemoveGlobalActorIsolation, View {
    private let content: (DocumentLaunchGeometryProxy) -> Content

    public init(@ViewBuilder content: @escaping (DocumentLaunchGeometryProxy) -> Content) {
        self.content = content
    }

    public var body: some View {
        content(DocumentLaunchGeometryProxy())
    }
}
