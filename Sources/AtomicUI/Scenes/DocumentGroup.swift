import Foundation
import Observation
import AtomicCore
import AtomicKit
#if canImport(UniformTypeIdentifiers)
import UniformTypeIdentifiers
#endif
#if os(macOS)
import AppKit
#endif

// MARK: - Documents that are open

/// A document that is open, already without its type.
@MainActor protocol _OpenDocument: AnyObject {
    /// Remembers how to undo the changes, and with that whether there is something to save.
    var undoManager: UndoManager? { get set }
    func wrapper(for type: UTType, existing: FileWrapper?) throws -> FileWrapper
    /// Reads the file again.
    func read(_ configuration: FileDocumentReadConfiguration) throws
}

/// A document that is a value: each change of its binding can be undone.
@MainActor @Observable final class _OpenValue<Document: FileDocument>: _OpenDocument {
    private(set) var document: Document
    @ObservationIgnored weak var undoManager: UndoManager?

    init(_ document: Document) { self.document = document }

    func change(_ new: Document) {
        let old = document
        document = new
        undoManager?.registerUndo(withTarget: self) { open in MainActor.assumeIsolated { open.change(old) } }
    }

    func wrapper(for type: UTType, existing: FileWrapper?) throws -> FileWrapper {
        try document.fileWrapper(configuration: FileDocumentWriteConfiguration(contentType: type, existingFile: existing))
    }

    func read(_ configuration: FileDocumentReadConfiguration) throws { document = try Document(configuration: configuration) }
}

/// A document that is an object, which registers its own changes with the undo manager.
@MainActor @Observable final class _OpenReference<Document: ReferenceFileDocument>: _OpenDocument {
    private(set) var document: Document
    @ObservationIgnored weak var undoManager: UndoManager?

    init(_ document: Document) { self.document = document }

    func wrapper(for type: UTType, existing: FileWrapper?) throws -> FileWrapper {
        try document.fileWrapper(snapshot: document.snapshot(contentType: type),
                                 configuration: FileDocumentWriteConfiguration(contentType: type, existingFile: existing))
    }

    func read(_ configuration: FileDocumentReadConfiguration) throws { document = try Document(configuration: configuration) }
}

/// What a document group knows of its documents.
@MainActor struct _DocumentKind {
    let documentType: Any.Type
    let readable: [UTType]
    let writable: [UTType]
    let isEditable: Bool
    /// Makes a new one, unless the group only shows them.
    let make: (() -> any _OpenDocument)?
    let read: (FileDocumentReadConfiguration) throws -> any _OpenDocument
    let view: (any _OpenDocument, URL?) -> AnyView
}

// MARK: - DocumentGroup

/// A scene that opens, edits and saves documents (`SwiftUI.DocumentGroup`).
public struct DocumentGroup<Document, Content: View>: Scene {
    let kind: _DocumentKind

    public var body: Never { fatalError("DocumentGroup is a primitive scene") }
}

extension DocumentGroup where Document: FileDocument {
    /// Creates and edits documents that are values.
    @MainActor @preconcurrency public init(
        newDocument: @autoclosure @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping (FileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(make: newDocument, content: editor)
    }

    /// Shows documents that are values, without changing them.
    @MainActor @preconcurrency public init(
        viewing documentType: Document.Type, @ViewBuilder viewer: @escaping (FileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(make: nil, content: viewer)
    }

    @MainActor private init(make: (() -> Document)?, content: @escaping (FileDocumentConfiguration<Document>) -> Content) {
        let isEditable = make != nil
        kind = _DocumentKind(
            documentType: Document.self, readable: Document.readableContentTypes, writable: Document.writableContentTypes,
            isEditable: isEditable, make: make.map { make in { _OpenValue(make()) } },
            read: { _OpenValue(try Document(configuration: $0)) },
            view: { open, url in
                guard let open = open as? _OpenValue<Document> else { return AnyView(EmptyView()) }
                return AnyView(_ValueDocumentView(open: open, url: url, isEditable: isEditable, content: content))
            })
    }
}

extension DocumentGroup where Document: ReferenceFileDocument {
    /// Creates and edits documents that are objects.
    @MainActor @preconcurrency public init(
        newDocument: @escaping @Sendable () -> Document,
        @ViewBuilder editor: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(make: newDocument, content: editor)
    }

    /// Shows documents that are objects, without changing them.
    @MainActor @preconcurrency public init(
        viewing documentType: Document.Type,
        @ViewBuilder viewer: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) {
        self.init(make: nil, content: viewer)
    }

    @MainActor private init(
        make: (() -> Document)?, content: @escaping (ReferenceFileDocumentConfiguration<Document>) -> Content
    ) {
        let isEditable = make != nil
        kind = _DocumentKind(
            documentType: Document.self, readable: Document.readableContentTypes, writable: Document.writableContentTypes,
            isEditable: isEditable, make: make.map { make in { _OpenReference(make()) } },
            read: { _OpenReference(try Document(configuration: $0)) },
            view: { open, url in
                guard let open = open as? _OpenReference<Document> else { return AnyView(EmptyView()) }
                return AnyView(_ReferenceDocumentView(open: open, url: url, isEditable: isEditable, content: content))
            })
    }
}

private struct _ValueDocumentView<Document: FileDocument, Content: View>: _RemoveGlobalActorIsolation, View {
    let open: _OpenValue<Document>
    let url: URL?
    let isEditable: Bool
    let content: (FileDocumentConfiguration<Document>) -> Content

    var body: some View {
        // Reading it here makes the content again when it changes.
        _ = open.document
        let open = open, isEditable = isEditable
        let binding = Binding<Document>(
            get: { MainActor.assumeIsolated { _Unchecked(value: open.document) }.value },
            set: { new in
                let new = _Unchecked(value: new)
                MainActor.assumeIsolated { if isEditable { open.change(new.value) } }
            })
        return content(FileDocumentConfiguration(document: binding, fileURL: url, isEditable: isEditable))
            .environment(\._documentConfiguration, DocumentConfiguration(isEditable: isEditable, fileURL: url))
    }
}

private struct _ReferenceDocumentView<Document: ReferenceFileDocument, Content: View>: _RemoveGlobalActorIsolation, View {
    let open: _OpenReference<Document>
    let url: URL?
    let isEditable: Bool
    let content: (ReferenceFileDocumentConfiguration<Document>) -> Content

    var body: some View {
        content(ReferenceFileDocumentConfiguration(document: open.document, fileURL: url, isEditable: isEditable))
            .environment(\._documentConfiguration, DocumentConfiguration(isEditable: isEditable, fileURL: url))
    }
}

/// Carries a value that is only used in the main thread through a closure that does not know it.
struct _Unchecked<Value>: @unchecked Sendable { let value: Value }

extension DocumentGroup: _SceneInternal, _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        #if os(macOS)
        [_SceneEntry(kind: .document, title: "", run: { entry in
            _DocumentController.add(kind, entry)
            return []
        }, follow: { entry, index in _DocumentController.follow(kind, entry, at: index) })]
        #elseif os(Windows)
        [_SceneEntry(kind: .document, title: "", run: { entry in
            _DocumentController.add(kind, entry)
            return []
        }, follow: { entry, index in _DocumentController.follow(kind, entry, at: index) })]
        #else
        []
        #endif
    }

    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] { _entries().flatMap { $0.makeWindows() } }
}

#if os(macOS)
// MARK: - With the documents of AppKit

/// Knows the documents of the app, which its bundle may not say.
@MainActor final class _DocumentController: AppKit.NSDocumentController {
    private(set) static var kinds: [(kind: _DocumentKind, entry: _SceneEntry)] = []
    private static var installed: _DocumentController?

    /// Takes the documents of a scene, and opens a new one when the app starts with no window.
    static func add(_ kind: _DocumentKind, _ entry: _SceneEntry) {
        kinds.append((kind, entry))
        guard installed == nil else { return }
        // The first controller made is the one of the app.
        installed = _DocumentController()
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard let controller = installed, controller.documents.isEmpty, controller.defaultType != nil,
                      !AppKit.NSApplication.shared.windows.contains(where: \.isVisible) else { return }
                controller.newDocument(nil)
            }
        }
    }

    static func follow(_ kind: _DocumentKind, _ entry: _SceneEntry, at index: Int) {
        guard kinds.indices.contains(index) else { return }
        kinds[index] = (kind, entry)
        for case let document as _HostedDocument in installed?.documents ?? [] where document.index == index { document.show() }
    }

    /// The scene for a type of file.
    static func index(for type: String, toMake: Bool = false) -> Int? {
        guard let type = UTType(type) else { return nil }
        return kinds.firstIndex { place in
            (!toMake || place.kind.make != nil) && (place.kind.readable + place.kind.writable).contains { type.conforms(to: $0) }
        }
    }

    /// Forgets the documents of the app, for the tests.
    static func reset() { kinds = [] }

    override var documentClassNames: [String] { [NSStringFromClass(_HostedDocument.self)] }

    override var defaultType: String? {
        Self.kinds.first { $0.kind.make != nil }.flatMap { ($0.kind.writable.first ?? $0.kind.readable.first)?.identifier }
    }

    override func documentClass(forType typeName: String) -> AnyClass? {
        Self.index(for: typeName) == nil ? nil : _HostedDocument.self
    }

    override func typeForContents(of url: URL) throws -> String {
        let type = try url.resourceValues(forKeys: [.contentTypeKey]).contentType ?? UTType(filenameExtension: url.pathExtension)
        guard let type, Self.index(for: type.identifier) != nil else {
            throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
        }
        return type.identifier
    }

    override func displayName(forType typeName: String) -> String? { UTType(typeName)?.localizedDescription ?? typeName }

    override func beginOpenPanel(_ panel: AppKit.NSOpenPanel, forTypes types: [String]?,
                                 completionHandler: @escaping (Int) -> Void) {
        panel.allowedContentTypes = Self.kinds.flatMap(\.kind.readable)
        super.beginOpenPanel(panel, forTypes: nil, completionHandler: completionHandler)
    }
}

/// A document of AppKit with the content of a scene: it saves, opens recent ones, keeps versions and asks before closing.
@objc(AtomicUIHostedDocument) final class _HostedDocument: AppKit.NSDocument {
    private(set) var index = 0
    private(set) var open: (any _OpenDocument)?
    private var window: AtomicKit.NSWindow?
    private var source: _SceneSource?

    override class var autosavesInPlace: Bool { true }
    override class var readableTypes: [String] {
        MainActor.assumeIsolated { _DocumentController.kinds.flatMap { $0.kind.readable.map(\.identifier) } }
    }
    override class func isNativeType(_ type: String) -> Bool { true }

    override func writableTypes(for operation: AppKit.NSDocument.SaveOperationType) -> [String] {
        MainActor.assumeIsolated {
            _DocumentController.kinds.indices.contains(index)
                ? _DocumentController.kinds[index].kind.writable.map(\.identifier) : []
        }
    }

    /// Takes the place of a new document.
    func start(_ kind: Int, with open: (any _OpenDocument)? = nil) {
        index = kind
        self.open = open ?? _DocumentController.kinds[kind].kind.make?()
        self.open?.undoManager = undoManager
    }

    override func makeWindowControllers() {
        if open == nil, let kind = _DocumentController.index(for: fileType ?? "", toMake: true) { start(kind) }
        let entry = _DocumentController.kinds[index].entry
        let source = _SceneSource(content: content, environment: entry.changesToEnvironment)
        let made = WindowGroup<AnyView>.makeNativeWindow(title: nil, showing: _SceneRoot(source: source))
        entry.configure.forEach { $0(made) }
        let native = made.ensureNativeAppKitWindow()
        _ScenePhases.shared.follow(native, showing: source)
        self.source = source
        window = made
        if let placement = entry.placement { _WindowPlacing.place(native, as: placement) } else { native.center() }
        let controller = AppKit.NSWindowController(window: native)
        controller.shouldCascadeWindows = entry.placement == nil
        addWindowController(controller)
    }

    private var content: AnyView {
        guard let open, _DocumentController.kinds.indices.contains(index) else { return AnyView(EmptyView()) }
        return _DocumentController.kinds[index].kind.view(open, fileURL)
    }

    /// Shows what the scene says now.
    func show() {
        guard let source, _DocumentController.kinds.indices.contains(index) else { return }
        source.environment = _DocumentController.kinds[index].entry.changesToEnvironment
        source.content = content
    }

    override var fileURL: URL? {
        didSet {
            guard fileURL != oldValue else { return }
            Task { @MainActor [weak self] in self?.show() }
        }
    }

    override func fileWrapper(ofType typeName: String) throws -> FileWrapper {
        guard let open, let type = UTType(typeName) else { throw CocoaError(.fileWriteUnknown) }
        let existing = fileURL.flatMap { try? FileWrapper(url: $0) }
        return try open.wrapper(for: type, existing: existing)
    }

    override nonisolated func read(from fileWrapper: FileWrapper, ofType typeName: String) throws {
        let wrapper = _Unchecked(value: fileWrapper)
        try MainActor.assumeIsolated {
            guard let kind = _DocumentController.index(for: typeName), let type = UTType(typeName) else {
                throw CocoaError(.fileReadUnknown)
            }
            let configuration = FileDocumentReadConfiguration(contentType: type, file: wrapper.value)
            if let open { return try open.read(configuration) }
            start(kind, with: try _DocumentController.kinds[kind].kind.read(configuration))
        }
    }
}
#endif

// MARK: - Actions

/// An action that creates a document (`SwiftUI.NewDocumentAction`).
@MainActor @preconcurrency public struct NewDocumentAction {
    private let handler: (@Sendable () -> Void)?

    public nonisolated init() { handler = nil }
    @_spi(Host) public nonisolated init(action: @escaping @Sendable () -> Void) { handler = action }

    /// Opens a window with a new document of the first group that creates them.
    public func callAsFunction() {
        if let handler { return handler() }
        #if os(macOS)
        AppKit.NSDocumentController.shared.newDocument(nil)
        #elseif os(Windows)
        AtomicKit.NSDocumentController.shared.newDocument(nil)
        #endif
    }

    /// Opens a window with a document that is a value.
    public func callAsFunction<D: FileDocument>(_ newDocument: @autoclosure @escaping @Sendable () -> D) {
        if let handler { return handler() }
        #if os(macOS)
        show(D.self, _OpenValue(newDocument()))
        #elseif os(Windows)
        show(D.self, _OpenValue(newDocument()))
        #endif
    }

    /// Opens a window with a document that is an object.
    public func callAsFunction<D: ReferenceFileDocument>(_ newDocument: @escaping @Sendable () -> D) {
        if let handler { return handler() }
        #if os(macOS)
        show(D.self, _OpenReference(newDocument()))
        #elseif os(Windows)
        show(D.self, _OpenReference(newDocument()))
        #endif
    }

    /// Opens a new document of a type of file.
    public func callAsFunction(contentType: UTType) {
        if let handler { return handler() }
        #if os(macOS)
        guard let index = _DocumentController.index(for: contentType.identifier, toMake: true),
              let open = _DocumentController.kinds[index].kind.make?() else { return }
        show(_DocumentController.kinds[index].kind.documentType, open)
        #elseif os(Windows)
        guard let index = _DocumentController.index(for: contentType.identifier, toMake: true),
              let open = _DocumentController.kinds[index].kind.make?() else { return }
        show(_DocumentController.kinds[index].kind.documentType, open)
        #endif
    }

    #if os(macOS)
    private func show(_ type: Any.Type, _ open: any _OpenDocument) {
        guard let index = _DocumentController.kinds.firstIndex(where: { $0.kind.documentType == type }) else { return }
        let document = _HostedDocument()
        document.fileType = _DocumentController.kinds[index].kind.writable.first?.identifier
        document.start(index, with: open)
        AppKit.NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
    }
    #endif
}

/// An action that opens a document (`SwiftUI.OpenDocumentAction`).
@MainActor @preconcurrency public struct OpenDocumentAction {
    private let handler: (@Sendable (URL) -> Void)?

    public nonisolated init() { handler = nil }
    @_spi(Host) public nonisolated init(action: @escaping @Sendable (URL) -> Void) { handler = action }

    /// Opens the document of a file, or brings its window to the front.
    public func callAsFunction(at url: URL) async throws {
        if let handler { return handler(url) }
        #if os(macOS)
        _ = try await AppKit.NSDocumentController.shared.openDocument(withContentsOf: url, display: true)
        #elseif os(Windows)
        _ = try await AtomicKit.NSDocumentController.shared.openDocument(withContentsOf: url, display: true)
        #endif
    }
}

#if os(Windows)
// MARK: - With the documents of AtomicKit, as on the Mac with those of AppKit

extension NewDocumentAction {
    /// Opens a window with a document of the group of its type.
    fileprivate func show(_ type: Any.Type, _ open: any _OpenDocument) {
        guard let index = _DocumentController.kinds.firstIndex(where: { $0.kind.documentType == type }) else { return }
        let document = _HostedDocument()
        document.fileType = _DocumentController.firstType(of: _DocumentController.kinds[index].kind).identifier
        document.start(index, with: open)
        AtomicKit.NSDocumentController.shared.addDocument(document)
        document.makeWindowControllers()
        document.showWindows()
    }
}

/// Knows the documents of the app.
@MainActor final class _DocumentController: AtomicKit.NSDocumentController {
    private(set) static var kinds: [(kind: _DocumentKind, entry: _SceneEntry)] = []
    private static var installed: _DocumentController?

    /// Takes the documents of a scene, and opens a new one when the app starts with no window.
    static func add(_ kind: _DocumentKind, _ entry: _SceneEntry) {
        kinds.append((kind, entry))
        guard installed == nil else { return }
        // The first controller made is the one of the app.
        installed = _DocumentController()
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                guard let controller = installed, controller.documents.isEmpty, controller.defaultType != nil,
                      !AtomicKit.NSApplication.shared.windows.contains(where: \.isVisible) else { return }
                controller.newDocument(nil)
            }
        }
    }

    static func follow(_ kind: _DocumentKind, _ entry: _SceneEntry, at index: Int) {
        guard kinds.indices.contains(index) else { return }
        kinds[index] = (kind, entry)
        for case let document as _HostedDocument in installed?.documents ?? [] where document.index == index { document.show() }
    }

    /// The scene for a type of file: one that names it.
    static func index(for type: String, toMake: Bool = false) -> Int? {
        kinds.firstIndex { place in
            (!toMake || place.kind.make != nil)
                && ((place.kind.readable + place.kind.writable).contains { $0.identifier == type } || firstType(of: place.kind).identifier == type)
        }
    }

    /// The type a scene reads its files as.
    static func firstType(of kind: _DocumentKind) -> UTType { kind.readable.first ?? kind.writable.first ?? UTType.data }

    /// Forgets the documents of the app, for the tests.
    static func reset() { kinds = [] }

    override var defaultType: String? {
        Self.kinds.first { $0.kind.make != nil }.flatMap { ($0.kind.writable.first ?? $0.kind.readable.first)?.identifier }
    }

    override func documentClass(forType typeName: String) -> AnyClass? {
        Self.index(for: typeName) == nil ? nil : _HostedDocument.self
    }

    /// The type of the first scene that reads the file.
    override func typeForContents(of url: URL) throws -> String {
        let wrapper = FileWrapper(regularFileWithContents: try Data(contentsOf: url))
        for item in Self.kinds {
            let type = Self.firstType(of: item.kind)
            if (try? item.kind.read(FileDocumentReadConfiguration(contentType: type, file: wrapper))) != nil {
                return type.identifier
            }
        }
        throw CocoaError(.fileReadUnknown, userInfo: [NSURLErrorKey: url])
    }
}

/// A document of AtomicKit with the content of a scene.
final class _HostedDocument: AtomicKit.NSDocument {
    private(set) var index = 0
    private(set) var open: (any _OpenDocument)?
    private var window: AtomicKit.NSWindow?
    private var source: _SceneSource?

    /// Takes the place of a new document.
    func start(_ kind: Int, with open: (any _OpenDocument)? = nil) {
        index = kind
        self.open = open ?? _DocumentController.kinds[kind].kind.make?()
        self.open?.undoManager = undoManager
    }

    override func makeWindowControllers() {
        if open == nil, let kind = _DocumentController.index(for: fileType ?? "", toMake: true) { start(kind) }
        let entry = _DocumentController.kinds[index].entry
        let source = _SceneSource(content: content, environment: entry.changesToEnvironment)
        let made = WindowGroup<AnyView>.makeNativeWindow(title: nil, showing: AnyView(_SceneRoot(source: source)))
        made.isReleasedWhenClosed = false
        entry.configure.forEach { $0(made) }
        _ScenePhases.shared.follow(made, showing: source)
        self.source = source
        window = made
        if let placement = entry.placement { _WindowPlacing.place(made, as: placement) } else { made.center() }
        let controller = AtomicKit.NSWindowController(window: made)
        controller.shouldCascadeWindows = entry.placement == nil
        addWindowController(controller)
    }

    private var content: AnyView {
        guard let open, _DocumentController.kinds.indices.contains(index) else { return AnyView(EmptyView()) }
        return _DocumentController.kinds[index].kind.view(open, fileURL)
    }

    /// Shows what the scene says now.
    func show() {
        guard let source, _DocumentController.kinds.indices.contains(index) else { return }
        source.environment = _DocumentController.kinds[index].entry.changesToEnvironment
        source.content = content
    }

    /// Reads the file with the first scene of its type that can.
    override nonisolated func read(from data: Data, ofType typeName: String) throws {
        let wrapper = _Unchecked(value: FileWrapper(regularFileWithContents: data))
        try MainActor.assumeIsolated {
            for (kind, item) in _DocumentController.kinds.enumerated() where _DocumentController.firstType(of: item.kind).identifier == typeName {
                let configuration = FileDocumentReadConfiguration(contentType: UTType(typeName), file: wrapper.value)
                guard let read = try? item.kind.read(configuration) else { continue }
                start(kind, with: read)
                return
            }
            throw CocoaError(.fileReadUnknown)
        }
    }
}
#endif

private struct NewDocumentKey: EnvironmentKey { static var defaultValue: NewDocumentAction { NewDocumentAction() } }
private struct OpenDocumentKey: EnvironmentKey { static var defaultValue: OpenDocumentAction { OpenDocumentAction() } }

extension EnvironmentValues {
    /// Creates a document (`SwiftUI.EnvironmentValues.newDocument`).
    public var newDocument: NewDocumentAction {
        get { self[NewDocumentKey.self] }
        @_spi(Host) set { self[NewDocumentKey.self] = newValue }
    }

    /// Opens a document (`SwiftUI.EnvironmentValues.openDocument`).
    public var openDocument: OpenDocumentAction {
        get { self[OpenDocumentKey.self] }
        @_spi(Host) set { self[OpenDocumentKey.self] = newValue }
    }
}

/// A button that creates a document (`SwiftUI.NewDocumentButton`).
@MainActor @preconcurrency public struct NewDocumentButton: View {
    private let label: Text
    private let create: @MainActor (NewDocumentAction, OpenDocumentAction) -> Void
    @Environment(\.newDocument) private var newDocument
    @Environment(\.openDocument) private var openDocument

    private init(label: Text?, create: @escaping @MainActor (NewDocumentAction, OpenDocumentAction) -> Void) {
        self.label = label ?? Text(verbatim: "New Document")
        self.create = create
    }

    public var body: some View {
        let (create, newDocument, openDocument) = (create, newDocument, openDocument)
        Button(action: { MainActor.assumeIsolated { create(newDocument, openDocument) } }) { label }
    }

    /// Creates a document of that type of file, or of the first one the app can create.
    public init(_ label: Text? = nil, contentType: UTType? = nil) {
        self.init(label: label) { new, _ in
            if let contentType { new(contentType: contentType) } else { new() }
        }
    }

    public init(_ title: LocalizedStringKey, contentType: UTType? = nil) {
        self.init(Text(title), contentType: contentType)
    }

    @_disfavoredOverload
    public init(_ title: LocalizedStringResource, contentType: UTType? = nil) {
        self.init(Text(title), contentType: contentType)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, contentType: UTType? = nil) {
        self.init(Text(title), contentType: contentType)
    }

    /// Creates the document that `prepareDocument` gives, or a new one when it gives none.
    public init<D: FileDocument>(_ label: Text? = nil, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(label: label) { new, _ in
            Task { @MainActor in
                if let document = try await prepareDocument() {
                    nonisolated(unsafe) let made = document
                    new(made)
                } else if let type = contentType ?? D.readableContentTypes.first {
                    new(contentType: type)
                }
            }
        }
    }

    public init<D: FileDocument>(_ title: LocalizedStringKey, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(Text(title), for: documentType, contentType: contentType, prepareDocument: prepareDocument)
    }

    @_disfavoredOverload
    public init<D: FileDocument>(_ title: LocalizedStringResource, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(Text(title), for: documentType, contentType: contentType, prepareDocument: prepareDocument)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, D: FileDocument>(_ title: S, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(Text(title), for: documentType, contentType: contentType, prepareDocument: prepareDocument)
    }

    /// Creates the document that `prepareDocument` gives, or a new one when it gives none.
    public init<D: ReferenceFileDocument>(_ label: Text? = nil, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(label: label) { new, _ in
            Task { @MainActor in
                if let document = try await prepareDocument() {
                    nonisolated(unsafe) let made = document
                    new { made }
                } else if let type = contentType ?? D.readableContentTypes.first {
                    new(contentType: type)
                }
            }
        }
    }

    public init<D: ReferenceFileDocument>(_ title: LocalizedStringKey, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(Text(title), for: documentType, contentType: contentType, prepareDocument: prepareDocument)
    }

    @_disfavoredOverload
    public init<D: ReferenceFileDocument>(_ title: LocalizedStringResource, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(Text(title), for: documentType, contentType: contentType, prepareDocument: prepareDocument)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, D: ReferenceFileDocument>(_ title: S, for documentType: D.Type = D.self, contentType: UTType? = nil,
                            prepareDocument: @escaping () async throws -> D? = { nil }) {
        self.init(Text(title), for: documentType, contentType: contentType, prepareDocument: prepareDocument)
    }

    /// Opens the file that `prepareDocumentURL` gives, or a new document when it gives none.
    public init(_ label: Text? = nil, contentType: UTType, prepareDocumentURL: @escaping () async throws -> URL? = { nil }) {
        self.init(label: label) { new, open in
            Task { @MainActor in
                if let url = try await prepareDocumentURL() { try await open(at: url) } else { new(contentType: contentType) }
            }
        }
    }

    public init(_ title: LocalizedStringKey, contentType: UTType, prepareDocumentURL: @escaping () async throws -> URL? = { nil }) {
        self.init(Text(title), contentType: contentType, prepareDocumentURL: prepareDocumentURL)
    }

    @_disfavoredOverload
    public init(_ title: LocalizedStringResource, contentType: UTType, prepareDocumentURL: @escaping () async throws -> URL? = { nil }) {
        self.init(Text(title), contentType: contentType, prepareDocumentURL: prepareDocumentURL)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, contentType: UTType, prepareDocumentURL: @escaping () async throws -> URL? = { nil }) {
        self.init(Text(title), contentType: contentType, prepareDocumentURL: prepareDocumentURL)
    }
}
