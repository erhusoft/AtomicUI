#if canImport(UniformTypeIdentifiers)
import Foundation
import AtomicUniformTypeIdentifiers
import AtomicKit
#if os(macOS)
import class AppKit.NSOpenPanel
import protocol AppKit.NSOpenSavePanelDelegate
import struct AppKit.NSUserInterfaceItemIdentifier
#endif
import AtomicCore

/// Shows the open and save panels of the file importers and exporters.
@MainActor
enum FilePanel {
    /// A panel to show, and what to do with the files chosen in it.
    struct Request {
        /// Whether it saves a file rather than opens some.
        var isSave: Bool
        var types: [UTType]
        var allowsMultipleSelection = false
        var defaultFilename: String?
        /// What the button that accepts says, unless the views ask for something else.
        var confirmation: String?
        /// What the views around it ask for.
        var settings = FileDialogSettings()
        /// Takes the chosen files, or `nil` when the user cancelled.
        var complete: ([URL]?) -> Void
    }

    /// Shows a panel. Tests replace it.
    static var present: @MainActor (Request) -> Void = presentNative

    /// Builds and configures the cross-platform `AtomicKit` file panel for `request`.
    static func makePanel(for request: Request) -> AtomicKit.NSSavePanel {
        let panel: AtomicKit.NSSavePanel
        if request.isSave {
            panel = AtomicKit.NSSavePanel()
            panel.nameFieldStringValue = request.defaultFilename ?? ""
        } else {
            let open = AtomicKit.NSOpenPanel()
            open.allowsMultipleSelection = request.allowsMultipleSelection
            open.canChooseFiles = true
            open.canChooseDirectories = request.types.contains { $0.conforms(to: .folder) }
            panel = open
        }
        let settings = request.settings
        if let directory = settings.directory { panel.directoryURL = directory }
        if let prompt = settings.confirmationLabel ?? request.confirmation { panel.prompt = prompt }
        panel.canCreateDirectories = true
        if !request.types.isEmpty { panel.allowedContentTypes = request.types }
        #if os(macOS)
        panel.configure = { native in
            native.message = settings.message ?? ""
            if let prompt = settings.confirmationLabel ?? request.confirmation { native.prompt = prompt }
            if let label = settings.filenameLabel { native.nameFieldLabel = label }
            if let directory = settings.directory { native.directoryURL = directory }
            if let id = settings.customizationID { native.identifier = NSUserInterfaceItemIdentifier(id) }
            native.showsHiddenFiles = settings.options.contains(.includeHiddenFiles)
            native.treatsFilePackagesAsDirectories = settings.options.contains(.enumeratePackages)
            native.isExtensionHidden = !settings.options.contains(.displayFileExtensions)
            native.canCreateDirectories = true
            if let open = native as? AppKit.NSOpenPanel { open.resolvesAliases = !settings.keepsAliases }
            if let isEnabled = settings.isEnabled {
                let filter = FilePanelFilter(isEnabled)
                native.delegate = filter
                // The panel holds its delegate weakly.
                objc_setAssociatedObject(native, &FilePanelFilter.key, filter, .OBJC_ASSOCIATION_RETAIN)
            }
        }
        #endif
        return panel
    }

    /// Shows a file panel through `AtomicKit`, attached to the key window when there is one.
    static func presentNative(_ request: Request) {
        let panel = makePanel(for: request)
        panel.beginModalOrSheetForKeyWindow { response in
            guard response == .OK else { return request.complete(nil) }
            if let open = panel as? AtomicKit.NSOpenPanel { request.complete(open.urls) } else { request.complete(panel.url.map { [$0] }) }
        }
    }
}

#if os(macOS)
/// Lets only some files be chosen; the folders can always be opened.
private final class FilePanelFilter: NSObject, NSOpenSavePanelDelegate {
    nonisolated(unsafe) static var key: UInt8 = 0
    private let isEnabled: (URL) -> Bool

    init(_ isEnabled: @escaping (URL) -> Bool) { self.isEnabled = isEnabled }

    func panel(_ sender: Any, shouldEnable url: URL) -> Bool { url.hasDirectoryPath || isEnabled(url) }
}
#endif

/// Shows a file panel each time `isPresented` becomes true, and hides it, setting `isPresented` back to false,
/// once the user is done.
struct FilePanelModifier: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce {
    @Binding var isPresented: Bool
    @Environment(\._fileDialog) private var settings
    let request: (_ done: @escaping () -> Void) -> FilePanel.Request

    nonisolated init(isPresented: Binding<Bool>, request: @escaping (_ done: @escaping () -> Void) -> FilePanel.Request) {
        _isPresented = isPresented
        self.request = request
    }

    func body(content: Content) -> some View {
        content.onChange(of: isPresented, initial: true) { _, presented in
            guard presented else { return }
            let isPresented = $isPresented
            var made = request { isPresented.wrappedValue = false }
            made.settings = settings
            nonisolated(unsafe) let request = made
            // Out of the update that changed the value.
            DispatchQueue.main.async { MainActor.assumeIsolated { FilePanel.present(request) } }
        }
    }
}

nonisolated extension View {
    /// Lets the user choose a file of one of `allowedContentTypes` while `isPresented` is true
    /// (`SwiftUI.View.fileImporter(isPresented:allowedContentTypes:onCompletion:)`).
    ///
    /// `onCompletion` is not called when the user cancels.
    nonisolated public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType],
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: allowedContentTypes, allowsMultipleSelection: false) {
            onCompletion($0.flatMap { urls in
                urls.first.map { .success($0) } ?? .failure(CocoaError(.fileNoSuchFile))
            })
        }
    }

    /// Lets the user choose files of `allowedContentTypes`, several if `allowsMultipleSelection`, while
    /// `isPresented` is true (`SwiftUI.View.fileImporter(isPresented:allowedContentTypes:allowsMultipleSelection:onCompletion:)`).
    ///
    /// `onCompletion` is not called when the user cancels.
    nonisolated public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View {
        fileImporter(isPresented: isPresented, allowedContentTypes: allowedContentTypes,
                     allowsMultipleSelection: allowsMultipleSelection, onCompletion: onCompletion, onCancellation: {})
    }

    /// Lets the user choose files, and hears when the user cancels
    /// (`SwiftUI.View.fileImporter(isPresented:allowedContentTypes:allowsMultipleSelection:onCompletion:onCancellation:)`).
    nonisolated public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void,
        onCancellation: @escaping () -> Void
    ) -> some View {
        modifier(FilePanelModifier(isPresented: isPresented) { done in
            FilePanel.Request(isSave: false, types: allowedContentTypes,
                              allowsMultipleSelection: allowsMultipleSelection) { urls in
                done()
                if let urls { onCompletion(.success(urls)) } else { onCancellation() }
            }
        })
    }

    /// Lets the user choose where to save `document` while `isPresented` is true, and writes it there
    /// (`SwiftUI.View.fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:)`).
    ///
    /// `onCompletion` is not called when the user cancels.
    nonisolated public func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        fileExporter(isPresented: isPresented, document: document, contentType: contentType,
                     defaultFilename: defaultFilename, onCompletion: onCompletion, onCancellation: {})
    }

    /// Lets the user choose where to save `document`, and hears when the user cancels
    /// (`SwiftUI.View.fileExporter(isPresented:document:contentType:defaultFilename:onCompletion:onCancellation:)`).
    nonisolated public func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void,
        onCancellation: @escaping () -> Void
    ) -> some View {
        modifier(FilePanelModifier(isPresented: isPresented) { done in
            FilePanel.Request(isSave: true, types: [contentType], defaultFilename: defaultFilename) { urls in
                done()
                guard let url = urls?.first else { return onCancellation() }
                guard let document else { return onCompletion(.failure(CocoaError(.fileNoSuchFile))) }
                onCompletion(Result {
                    try document.fileWrapper(configuration: .init(existingFile: nil))
                        .write(to: url, options: .atomic, originalContentsURL: nil)
                    return url
                })
            }
        })
    }
}
#endif
