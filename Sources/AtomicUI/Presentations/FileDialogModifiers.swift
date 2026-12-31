#if canImport(UniformTypeIdentifiers)
import Foundation
import AtomicUniformTypeIdentifiers
import AtomicCoreTransferable
import AtomicKit
import AtomicCore

/// What the views around a file dialog say of it.
struct FileDialogSettings {
    var message: String?
    var confirmationLabel: String?
    var filenameLabel: String?
    var directory: URL?
    var customizationID: String?
    var options: FileDialogBrowserOptions = []
    /// Whether an alias is given as itself and not as the file it leads to.
    var keepsAliases = false
    var isEnabled: (@Sendable (URL) -> Bool)?
}

private struct FileDialogSettingsKey: EnvironmentKey {
    nonisolated(unsafe) static let defaultValue = FileDialogSettings()
}

extension EnvironmentValues {
    var _fileDialog: FileDialogSettings {
        get { self[FileDialogSettingsKey.self] }
        set { self[FileDialogSettingsKey.self] = newValue }
    }
}

/// The types an item can be written in.
private func _exportedTypes<T: Transferable>(of type: T.Type) -> [UTType] {
    if #available(macOS 15.2, *) { return T.exportedContentTypes() }
    return contentTypes(of: type)
}

/// The bytes of an item in a type.
private func _exported<T: Transferable>(_ item: T, as type: UTType) async throws -> Data {
    if #available(macOS 15.2, *) { return try await item.exported(as: type) }
    let provider = NSItemProvider()
    provider.register(item)
    return try await withCheckedThrowingContinuation { done in
        _ = provider.loadDataRepresentation(for: type) { data, error in
            done.resume(with: data.map { .success($0) } ?? .failure(error ?? CocoaError(.fileReadUnknown)))
        }
    }
}

nonisolated extension View {
    nonisolated private func fileDialog(_ change: @escaping (inout FileDialogSettings) -> Void) -> some View {
        transformEnvironment(\._fileDialog, transform: change)
    }

    /// Which files the dialogs of this view show (`SwiftUI.View.fileDialogBrowserOptions(_:)`).
    nonisolated public func fileDialogBrowserOptions(_ options: FileDialogBrowserOptions) -> some View {
        fileDialog { $0.options = options }
    }

    /// The button that accepts the dialogs of this view (`SwiftUI.View.fileDialogConfirmationLabel(_:)`).
    nonisolated public func fileDialogConfirmationLabel(_ label: Text?) -> some View {
        fileDialog { $0.confirmationLabel = label?.plainString }
    }
    nonisolated public func fileDialogConfirmationLabel(_ labelKey: LocalizedStringKey) -> some View {
        fileDialogConfirmationLabel(Text(labelKey))
    }
    @_disfavoredOverload
    nonisolated public func fileDialogConfirmationLabel<S: StringProtocol>(_ label: S) -> some View {
        fileDialogConfirmationLabel(Text(label))
    }

    /// The text at the top of the dialogs of this view (`SwiftUI.View.fileDialogMessage(_:)`).
    nonisolated public func fileDialogMessage(_ message: Text?) -> some View {
        fileDialog { $0.message = message?.plainString }
    }
    nonisolated public func fileDialogMessage(_ messageKey: LocalizedStringKey) -> some View {
        fileDialogMessage(Text(messageKey))
    }
    @_disfavoredOverload
    nonisolated public func fileDialogMessage<S: StringProtocol>(_ message: S) -> some View {
        fileDialogMessage(Text(message))
    }

    /// The text beside the name of the file (`SwiftUI.View.fileExporterFilenameLabel(_:)`).
    nonisolated public func fileExporterFilenameLabel(_ label: Text?) -> some View {
        fileDialog { $0.filenameLabel = label?.plainString }
    }
    nonisolated public func fileExporterFilenameLabel(_ labelKey: LocalizedStringKey) -> some View {
        fileExporterFilenameLabel(Text(labelKey))
    }
    @_disfavoredOverload
    nonisolated public func fileExporterFilenameLabel<S: StringProtocol>(_ label: S) -> some View {
        fileExporterFilenameLabel(Text(label))
    }

    /// Remembers the size and the folder of the dialogs apart from the others
    /// (`SwiftUI.View.fileDialogCustomizationID(_:)`).
    nonisolated public func fileDialogCustomizationID(_ id: String) -> some View {
        fileDialog { $0.customizationID = id }
    }

    /// The folder the dialogs first show (`SwiftUI.View.fileDialogDefaultDirectory(_:)`).
    nonisolated public func fileDialogDefaultDirectory(_ defaultDirectory: URL?) -> some View {
        fileDialog { $0.directory = defaultDirectory }
    }

    /// Whether an alias is given as itself (`SwiftUI.View.fileDialogImportsUnresolvedAliases(_:)`).
    nonisolated public func fileDialogImportsUnresolvedAliases(_ imports: Bool) -> some View {
        fileDialog { $0.keepsAliases = imports }
    }

    /// Which files can be chosen (`SwiftUI.View.fileDialogURLEnabled(_:)`).
    nonisolated public func fileDialogURLEnabled(_ predicate: Predicate<URL>) -> some View {
        fileDialog { $0.isEnabled = { (try? predicate.evaluate($0)) ?? false } }
    }

    // MARK: Moving

    /// Lets the user choose a folder to move a file to (`SwiftUI.View.fileMover(isPresented:file:onCompletion:)`).
    nonisolated public func fileMover(
        isPresented: Binding<Bool>, file: URL?, onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        fileMover(isPresented: isPresented, file: file, onCompletion: onCompletion, onCancellation: {})
    }

    nonisolated public func fileMover(
        isPresented: Binding<Bool>, file: URL?, onCompletion: @escaping (Result<URL, any Error>) -> Void,
        onCancellation: @escaping () -> Void
    ) -> some View {
        fileMover(isPresented: isPresented, files: file.map { [$0] } ?? [], onCompletion: { result in
            onCompletion(result.flatMap { urls in urls.first.map { .success($0) } ?? .failure(CocoaError(.fileNoSuchFile)) })
        }, onCancellation: onCancellation)
    }

    /// Lets the user choose a folder to move files to (`SwiftUI.View.fileMover(isPresented:files:onCompletion:)`).
    nonisolated public func fileMover<C: Collection>(
        isPresented: Binding<Bool>, files: C, onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View where C.Element == URL {
        fileMover(isPresented: isPresented, files: files, onCompletion: onCompletion, onCancellation: {})
    }

    nonisolated public func fileMover<C: Collection>(
        isPresented: Binding<Bool>, files: C, onCompletion: @escaping (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping () -> Void
    ) -> some View where C.Element == URL {
        folderPanel(isPresented, confirmation: "Move", onCompletion: onCompletion, onCancellation: onCancellation) { folder in
            try files.map { file in
                let target = folder.appendingPathComponent(file.lastPathComponent)
                try FileManager.default.moveItem(at: file, to: target)
                return target
            }
        }
    }

    // MARK: Exporting

    /// Lets the user choose where to save a document in one of several types
    /// (`SwiftUI.View.fileExporter(isPresented:document:contentTypes:defaultFilename:onCompletion:onCancellation:)`).
    nonisolated public func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>, document: D?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View {
        let types = contentTypes.isEmpty ? D.writableContentTypes : contentTypes
        return savePanel(isPresented, types: types, filename: defaultFilename, onCompletion: onCompletion,
                         onCancellation: onCancellation) { _ in
            guard let document else { throw CocoaError(.fileNoSuchFile) }
            return try document.fileWrapper(configuration: .init(existingFile: nil))
        }
    }

    /// The same for a document that is an object.
    nonisolated public func fileExporter<D: ReferenceFileDocument>(
        isPresented: Binding<Bool>, document: D?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View {
        let types = contentTypes.isEmpty ? D.writableContentTypes : contentTypes
        return savePanel(isPresented, types: types, filename: defaultFilename, onCompletion: onCompletion,
                         onCancellation: onCancellation) { type in
            guard let document else { throw CocoaError(.fileNoSuchFile) }
            return try document.fileWrapper(snapshot: document.snapshot(contentType: type),
                                            configuration: .init(existingFile: nil))
        }
    }

    /// Lets the user choose a folder for several documents
    /// (`SwiftUI.View.fileExporter(isPresented:documents:contentType:onCompletion:)`).
    nonisolated public func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentType: UTType,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View where C.Element: FileDocument {
        fileExporter(isPresented: isPresented, documents: documents, contentTypes: [contentType],
                     onCompletion: onCompletion, onCancellation: {})
    }

    nonisolated public func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [],
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View where C.Element: FileDocument {
        let type = contentTypes.first ?? C.Element.writableContentTypes.first
        return folderPanel(isPresented, confirmation: "Export", onCompletion: onCompletion, onCancellation: onCancellation) { folder in
            try documents.enumerated().map { index, document in
                let wrapper = try document.fileWrapper(configuration: .init(existingFile: nil))
                return try Self.write(wrapper, number: index, type: type, in: folder)
            }
        }
    }

    nonisolated public func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentType: UTType,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View where C.Element: ReferenceFileDocument {
        fileExporter(isPresented: isPresented, documents: documents, contentTypes: [contentType],
                     onCompletion: onCompletion, onCancellation: {})
    }

    nonisolated public func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentTypes: [UTType] = [],
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View where C.Element: ReferenceFileDocument {
        let type = contentTypes.first ?? C.Element.writableContentTypes.first ?? .data
        return folderPanel(isPresented, confirmation: "Export", onCompletion: onCompletion, onCancellation: onCancellation) { folder in
            try documents.enumerated().map { index, document in
                let wrapper = try document.fileWrapper(snapshot: document.snapshot(contentType: type),
                                                       configuration: .init(existingFile: nil))
                return try Self.write(wrapper, number: index, type: type, in: folder)
            }
        }
    }

    /// Lets the user choose where to save an item that can be transferred
    /// (`SwiftUI.View.fileExporter(isPresented:item:contentTypes:defaultFilename:onCompletion:onCancellation:)`).
    nonisolated public func fileExporter<T: Transferable>(
        isPresented: Binding<Bool>, item: T?, contentTypes: [UTType] = [], defaultFilename: String? = nil,
        onCompletion: @escaping (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View {
        let types = contentTypes.isEmpty ? _exportedTypes(of: T.self) : contentTypes
        return modifier(FilePanelModifier(isPresented: isPresented) { done in
            FilePanel.Request(isSave: true, types: types, defaultFilename: defaultFilename) { urls in
                done()
                guard let url = urls?.first else { return onCancellation() }
                guard let item else { return onCompletion(.failure(CocoaError(.fileNoSuchFile))) }
                let type = Self.type(of: url, among: types)
                nonisolated(unsafe) let (value, onCompletion) = (item, onCompletion)
                Task { @MainActor in
                    do {
                        try await _exported(value, as: type).write(to: url, options: .atomic)
                        onCompletion(.success(url))
                    } catch { onCompletion(.failure(error)) }
                }
            }
        })
    }

    /// The same for several items, in a folder.
    nonisolated public func fileExporter<C: Collection, T: Transferable>(
        isPresented: Binding<Bool>, items: C, contentTypes: [UTType] = [],
        onCompletion: @escaping (Result<[URL], any Error>) -> Void, onCancellation: @escaping () -> Void = {}
    ) -> some View where C.Element == T {
        let type = contentTypes.first ?? _exportedTypes(of: T.self).first ?? .data
        return modifier(FilePanelModifier(isPresented: isPresented) { done in
            var request = FilePanel.Request(isSave: false, types: [.folder]) { urls in
                done()
                guard let folder = urls?.first else { return onCancellation() }
                nonisolated(unsafe) let (items, onCompletion) = (Array(items), onCompletion)
                Task { @MainActor in
                    do {
                        var written: [URL] = []
                        for (index, item) in items.enumerated() {
                            let wrapper = FileWrapper(regularFileWithContents: try await _exported(item, as: type))
                            written.append(try Self.write(wrapper, number: index, type: type, in: folder))
                        }
                        onCompletion(.success(written))
                    } catch { onCompletion(.failure(error)) }
                }
            }
            request.confirmation = "Export"
            return request
        })
    }

    // MARK: Panels

    nonisolated private static func write(_ wrapper: FileWrapper, number: Int, type: UTType?, in folder: URL) throws -> URL {
        let name = wrapper.preferredFilename ?? (number == 0 ? "Untitled" : "Untitled \(number + 1)")
        var url = folder.appendingPathComponent(name)
        if url.pathExtension.isEmpty, let type { url.appendPathExtension(for: type) }
        try wrapper.write(to: url, options: .atomic, originalContentsURL: nil)
        return url
    }

    nonisolated private static func type(of url: URL, among types: [UTType]) -> UTType {
        types.first { $0.preferredFilenameExtension == url.pathExtension } ?? types.first ?? .data
    }

    nonisolated private func savePanel(
        _ isPresented: Binding<Bool>, types: [UTType], filename: String?,
        onCompletion: @escaping (Result<URL, any Error>) -> Void, onCancellation: @escaping () -> Void,
        make: @escaping (UTType) throws -> FileWrapper
    ) -> some View {
        modifier(FilePanelModifier(isPresented: isPresented) { done in
            FilePanel.Request(isSave: true, types: types, defaultFilename: filename) { urls in
                done()
                guard let url = urls?.first else { return onCancellation() }
                onCompletion(Result {
                    try make(Self.type(of: url, among: types)).write(to: url, options: .atomic, originalContentsURL: nil)
                    return url
                })
            }
        })
    }

    nonisolated private func folderPanel(
        _ isPresented: Binding<Bool>, confirmation: String, onCompletion: @escaping (Result<[URL], any Error>) -> Void,
        onCancellation: @escaping () -> Void, act: @escaping (URL) throws -> [URL]
    ) -> some View {
        modifier(FilePanelModifier(isPresented: isPresented) { done in
            var request = FilePanel.Request(isSave: false, types: [.folder]) { urls in
                done()
                guard let folder = urls?.first else { return onCancellation() }
                onCompletion(Result { try act(folder) })
            }
            request.confirmation = confirmation
            return request
        })
    }
}
#endif
