#if canImport(AppKit) && canImport(UniformTypeIdentifiers)
import AppKit
import UniformTypeIdentifiers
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
        /// Takes the chosen files, or `nil` when the user cancelled.
        var complete: ([URL]?) -> Void
    }

    /// Shows a panel. Tests replace it.
    static var present: @MainActor (Request) -> Void = presentNative

    /// Shows an AppKit panel, attached to the key window when there is one.
    static func presentNative(_ request: Request) {
        let panel: NSSavePanel
        if request.isSave {
            panel = NSSavePanel()
            panel.nameFieldStringValue = request.defaultFilename ?? ""
        } else {
            let open = NSOpenPanel()
            open.allowsMultipleSelection = request.allowsMultipleSelection
            open.canChooseFiles = true
            open.canChooseDirectories = request.types.contains { $0.conforms(to: .folder) }
            panel = open
        }
        if !request.types.isEmpty { panel.allowedContentTypes = request.types }
        let finish = { (response: NSApplication.ModalResponse) in
            guard response == .OK else { return request.complete(nil) }
            if let open = panel as? NSOpenPanel { request.complete(open.urls) } else { request.complete(panel.url.map { [$0] }) }
        }
        if let window = NSApp.keyWindow { panel.beginSheetModal(for: window, completionHandler: finish) } else { panel.begin(completionHandler: finish) }
    }
}

/// Shows a file panel each time `isPresented` becomes true, and hides it, setting `isPresented` back to false,
/// once the user is done.
private struct FilePanelModifier: ViewModifier {
    @Binding var isPresented: Bool
    let request: (_ done: @escaping () -> Void) -> FilePanel.Request

    func body(content: Content) -> some View {
        content.onChange(of: isPresented, initial: true) { _, presented in
            guard presented else { return }
            let isPresented = $isPresented
            nonisolated(unsafe) let request = request { isPresented.wrappedValue = false }
            // Out of the update that changed the value.
            DispatchQueue.main.async { MainActor.assumeIsolated { FilePanel.present(request) } }
        }
    }
}

extension View {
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
