// What the apps use of CoreTransferable, UniformTypeIdentifiers and AppKit, for the systems without them.
#if !canImport(Darwin)
import AtomicGraphics
import AtomicKit
@_spi(Host) import AtomicRender
@_spi(Host) import AtomicCore
import Foundation
#if os(Windows)
import Observation
#endif

// MARK: - Dragging

/// A value that can go from one view to another one.
public protocol Transferable {}
extension String: Transferable {}
extension Data: Transferable {}
extension URL: Transferable {}
extension Image: Transferable {}

nonisolated extension View {
    /// Lets this view be dragged, carrying `payload` (`SwiftUI.View.draggable(_:)`).
    public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some View {
        _onDragSource { _DragPayload(items: [payload()]) }
    }

    /// The same, while `preview` follows the pointer in its place (`SwiftUI.View.draggable(_:preview:)`).
    public func draggable<V: View, T: Transferable>(
        _ payload: @autoclosure @escaping () -> T, @ViewBuilder preview: () -> V
    ) -> some View {
        _onDragSource(preview: AnyView(preview())) { _DragPayload(items: [payload()]) }
    }

    /// Takes the values of `T` dropped on this view (`SwiftUI.View.dropDestination(for:action:isTargeted:)`). What comes
    /// from other apps is not taken yet.
    public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self,
        action: @escaping (_ items: [T], _ location: AtomicGraphics.CGPoint) -> Bool,
        isTargeted: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        _onDropTarget(_DropTarget(
            types: [], accepts: { $0.items.contains { $0 is T } }, targeted: isTargeted, moved: { _ in },
            perform: { payload, point in
                let values = payload.items.compactMap { $0 as? T }
                return !values.isEmpty && action(values, point.graphicsPoint)
            }))
    }
}

// MARK: - Files

/// Presents the native Windows open/save dialog via `AtomicKit.NSOpenPanel` / `NSSavePanel`.
private struct _WindowsFilePanel: _RemoveGlobalActorIsolation, ViewModifier {
    @Binding var isPresented: Bool
    let present: @MainActor () -> Void

    func body(content: Content) -> some View {
        let present = present
        return content.onChange(of: isPresented, initial: true) { _, presented in
            guard presented else { return }
            DispatchQueue.main.async {
                MainActor.assumeIsolated { present() }
            }
        }
    }
}

nonisolated extension View {
    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType],
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        nonisolated(unsafe) let presented = isPresented
        nonisolated(unsafe) let complete = onCompletion
        return modifier(_WindowsFilePanel(isPresented: isPresented) {
            let panel = AtomicKit.NSOpenPanel()
            panel.allowsMultipleSelection = false
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowedContentTypeIdentifiers = allowedContentTypes.map(\.identifier)
            panel.beginModalOrSheetForKeyWindow { response in
                presented.wrappedValue = false
                if response == .OK, let url = panel.url { complete(.success(url)) }
            }
        })
    }

    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View {
        nonisolated(unsafe) let presented = isPresented
        nonisolated(unsafe) let complete = onCompletion
        return modifier(_WindowsFilePanel(isPresented: isPresented) {
            let panel = AtomicKit.NSOpenPanel()
            panel.allowsMultipleSelection = allowsMultipleSelection
            panel.canChooseFiles = true
            panel.canChooseDirectories = false
            panel.allowedContentTypeIdentifiers = allowedContentTypes.map(\.identifier)
            panel.beginModalOrSheetForKeyWindow { response in
                presented.wrappedValue = false
                if response == .OK, !panel.urls.isEmpty { complete(.success(panel.urls)) }
            }
        })
    }

    public func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void,
        onCancellation: @escaping () -> Void = {}
    ) -> some View {
        nonisolated(unsafe) let presented = isPresented
        nonisolated(unsafe) let complete = onCompletion
        nonisolated(unsafe) let cancel = onCancellation
        nonisolated(unsafe) let doc = document
        return modifier(_WindowsFilePanel(isPresented: isPresented) {
            guard let document = doc else {
                presented.wrappedValue = false
                cancel()
                return
            }
            let panel = AtomicKit.NSSavePanel()
            if let defaultFilename { panel.nameFieldStringValue = defaultFilename }
            panel.allowedContentTypeIdentifiers = [contentType.identifier]
            panel.beginModalOrSheetForKeyWindow { response in
                presented.wrappedValue = false
                guard response == .OK, let url = panel.url else {
                    cancel()
                    return
                }
                do {
                    let config = FileDocumentWriteConfiguration(contentType: contentType)
                    let wrapper = try document.fileWrapper(configuration: config)
                    try (wrapper.regularFileContents ?? Data()).write(to: url, options: .atomic)
                    complete(.success(url))
                } catch {
                    complete(.failure(error))
                }
            }
        })
    }

    public func fileExporter<C: Collection>(
        isPresented: Binding<Bool>, documents: C, contentType: UTType,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void,
        onCancellation: @escaping () -> Void = {}
    ) -> some View where C.Element: FileDocument {
        nonisolated(unsafe) let presented = isPresented
        nonisolated(unsafe) let complete = onCompletion
        nonisolated(unsafe) let cancel = onCancellation
        nonisolated(unsafe) let list = Array(documents)
        return modifier(_WindowsFilePanel(isPresented: isPresented) {
            guard !list.isEmpty else {
                presented.wrappedValue = false
                cancel()
                return
            }
            let panel = AtomicKit.NSOpenPanel()
            panel.canChooseFiles = false
            panel.canChooseDirectories = true
            panel.allowsMultipleSelection = false
            panel.beginModalOrSheetForKeyWindow { response in
                presented.wrappedValue = false
                guard response == .OK, let folder = panel.url else {
                    cancel()
                    return
                }
                do {
                    var written: [URL] = []
                    for (index, doc) in list.enumerated() {
                        let ext = contentType.identifier.split(separator: ".").last.map(String.init) ?? "dat"
                        let url = folder.appendingPathComponent("Document \(index + 1).\(ext)")
                        let config = FileDocumentWriteConfiguration(contentType: contentType)
                        let wrapper = try doc.fileWrapper(configuration: config)
                        try (wrapper.regularFileContents ?? Data()).write(to: url, options: .atomic)
                        written.append(url)
                    }
                    complete(.success(written))
                } catch {
                    complete(.failure(error))
                }
            }
        })
    }

    public func fileExporter<D: ReferenceFileDocument>(
        isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void,
        onCancellation: @escaping () -> Void = {}
    ) -> some View {
        nonisolated(unsafe) let presented = isPresented
        nonisolated(unsafe) let complete = onCompletion
        nonisolated(unsafe) let cancel = onCancellation
        nonisolated(unsafe) let doc = document
        return modifier(_WindowsFilePanel(isPresented: isPresented) {
            guard let document = doc else {
                presented.wrappedValue = false
                cancel()
                return
            }
            let panel = AtomicKit.NSSavePanel()
            if let defaultFilename { panel.nameFieldStringValue = defaultFilename }
            panel.allowedContentTypeIdentifiers = [contentType.identifier]
            panel.beginModalOrSheetForKeyWindow { response in
                presented.wrappedValue = false
                guard response == .OK, let url = panel.url else {
                    cancel()
                    return
                }
                do {
                    let snapshot = try document.snapshot(contentType: contentType)
                    let config = FileDocumentWriteConfiguration(contentType: contentType)
                    let wrapper = try document.fileWrapper(snapshot: snapshot, configuration: config)
                    try (wrapper.regularFileContents ?? Data()).write(to: url, options: .atomic)
                    complete(.success(url))
                } catch {
                    complete(.failure(error))
                }
            }
        })
    }

    /// Presents a system save panel to move `file` to a user-chosen destination (`SwiftUI.View.fileMover`).
    public func fileMover(
        isPresented: Binding<Bool>,
        file: URL?,
        onCompletion: @escaping (Result<URL, any Error>) -> Void,
        onCancellation: @escaping () -> Void = {}
    ) -> some View {
        nonisolated(unsafe) let presented = isPresented
        nonisolated(unsafe) let source = file
        nonisolated(unsafe) let complete = onCompletion
        nonisolated(unsafe) let cancel = onCancellation
        return modifier(_WindowsFilePanel(isPresented: isPresented) {
            guard let source else {
                presented.wrappedValue = false
                cancel()
                return
            }
            let panel = AtomicKit.NSSavePanel()
            panel.nameFieldStringValue = source.lastPathComponent
            panel.beginModalOrSheetForKeyWindow { response in
                presented.wrappedValue = false
                guard response == .OK, let destination = panel.url else {
                    cancel()
                    return
                }
                do {
                    if FileManager.default.fileExists(atPath: destination.path) {
                        try FileManager.default.removeItem(at: destination)
                    }
                    try FileManager.default.moveItem(at: source, to: destination)
                    complete(.success(destination))
                } catch {
                    complete(.failure(error))
                }
            }
        })
    }

    /// Registers a handler to receive URLs opened by the application on Windows (`SwiftUI.View.onOpenURL(perform:)`).
    public func onOpenURL(perform action: @escaping (URL) -> Void) -> some View {
        modifier(_WindowsOpenURLModifier(action: action))
    }
}

@MainActor enum _WindowsOpenURLRegistry {
    private static var handlers: [UUID: (URL) -> Void] = [:]
    private static var pendingLaunchURLs: [URL] = {
        CommandLine.arguments.dropFirst().compactMap { arg -> URL? in
            guard arg.contains("://"), let url = URL(string: arg), url.scheme != nil else { return nil }
            return url
        }
    }()

    static func register(id: UUID, action: @escaping (URL) -> Void) {
        handlers[id] = action
        if !pendingLaunchURLs.isEmpty {
            let urls = pendingLaunchURLs
            pendingLaunchURLs = []
            for url in urls { action(url) }
        }
    }

    static func unregister(id: UUID) {
        handlers[id] = nil
    }

    static func deliver(_ url: URL) {
        if handlers.isEmpty {
            pendingLaunchURLs.append(url)
        } else {
            for handler in handlers.values { handler(url) }
        }
    }
}

private struct _WindowsOpenURLModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let action: (URL) -> Void
    @State private var token = UUID()

    func body(content: Content) -> some View {
        let id = token
        nonisolated(unsafe) let handler = action
        return content
            .onAppear {
                MainActor.assumeIsolated { _WindowsOpenURLRegistry.register(id: id, action: handler) }
            }
            .onDisappear {
                MainActor.assumeIsolated { _WindowsOpenURLRegistry.unregister(id: id) }
            }
    }
}

// MARK: - PasteButton

@MainActor @Observable private final class _WindowsPasteboardWatch {
    static let shared = _WindowsPasteboardWatch()
    private(set) var changes = NSPasteboard.general.changeCount
    @ObservationIgnored private var observer: (any NSObjectProtocol)?

    private init() {
        observer = NotificationCenter.default.addObserver(
            forName: NSApplication.didUpdateNotification, object: nil, queue: nil
        ) { [weak self] _ in
            MainActor.assumeIsolated {
                guard let self else { return }
                let count = NSPasteboard.general.changeCount
                if count != self.changes { self.changes = count }
            }
        }
    }
}

/// A button that reads the system clipboard (`SwiftUI.PasteButton`).
public struct PasteButton: _RemoveGlobalActorIsolation, View {
    private let hasContent: @MainActor () -> Bool
    private let perform: @MainActor () -> Void

    public init(supportedContentTypes: [String], payloadAction: @escaping ([Any]) -> Void) {
        nonisolated(unsafe) let action = payloadAction
        hasContent = {
            guard let text = NSPasteboard.general.string(forType: .string) else { return false }
            return !text.isEmpty
        }
        perform = {
            if let text = NSPasteboard.general.string(forType: .string), !text.isEmpty {
                action([text])
            }
        }
    }

    public init<T>(payloadType: T.Type, onPaste: @escaping ([T]) -> Void) {
        nonisolated(unsafe) let paste = onPaste
        hasContent = {
            guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else { return false }
            if T.self == String.self || T.self == Data.self { return true }
            if T.self == URL.self { return URL(string: text) != nil }
            return false
        }
        perform = {
            guard let text = NSPasteboard.general.string(forType: .string), !text.isEmpty else { return }
            if let value = text as? T {
                paste([value])
            } else if let data = text.data(using: .utf8) as? T {
                paste([data])
            } else if let url = URL(string: text) as? T {
                paste([url])
            }
        }
    }

    public var body: some View {
        let _ = MainActor.assumeIsolated { _WindowsPasteboardWatch.shared.changes }
        let enabled = MainActor.assumeIsolated { hasContent() }
        Button {
            MainActor.assumeIsolated { perform() }
        } label: {
            AtomicUI.Label("Paste", systemImage: "doc.on.clipboard")
        }
        .disabled(!enabled)
    }
}

/// A button that offers to copy or open what it shares (`SwiftUI.ShareLink`). Windows has no sheet of sharing in
/// AtomicUI yet: the menu that opens offers to copy what is shared to the clipboard, and to open an address.
public struct ShareLink<Item: Transferable, Label: View>: _RemoveGlobalActorIsolation, View {
    let shared: _SharedText
    let label: Label

    public init(item: Item, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        nonisolated(unsafe) let item = item
        shared = MainActor.assumeIsolated {
            _Sharing.shared(of: item, subject: subject?.displayString, message: message?.displayString)
        }
        self.label = label()
    }

    public var body: some View {
        let shared = shared
        Button {
            MainActor.assumeIsolated { _Sharing.present(shared) }
        } label: {
            label
        }
    }
}

extension ShareLink where Label == DefaultShareLinkLabel {
    @_disfavoredOverload
    public init(item: Item, subject: Text? = nil, message: Text? = nil) {
        self.init(item: item, subject: subject, message: message, label: { DefaultShareLinkLabel() })
    }

    @_disfavoredOverload
    public init(_ titleKey: LocalizedStringKey, item: Item, subject: Text? = nil, message: Text? = nil) {
        self.init(item: item, subject: subject, message: message, label: { DefaultShareLinkLabel(titleKey) })
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, item: Item, subject: Text? = nil, message: Text? = nil) {
        self.init(item: item, subject: subject, message: message, label: { DefaultShareLinkLabel(Text(verbatim: String(title))) })
    }
}

extension ShareLink where Label == AtomicUI.Label<Text, Image> {
    public init(item: Item, subject: Text? = nil, message: Text? = nil) {
        self.init("Share…", item: item, subject: subject, message: message)
    }

    public init(_ titleKey: LocalizedStringKey, item: Item, subject: Text? = nil, message: Text? = nil) {
        self.init(item: item, subject: subject, message: message) {
            AtomicUI.Label(titleKey, systemImage: "square.and.arrow.up")
        }
    }
}

// MARK: - Colors and images of AtomicKit

extension Color {
    /// The color of AtomicKit, in the light and in the dark (`SwiftUI.Color.init(nsColor:)`).
    public init(nsColor: AtomicKit.NSColor) {
        func gray(_ light: Double, _ lightAlpha: Double, _ dark: Double, _ darkAlpha: Double) -> Color {
            Color(_light: Color(white: light / 255, opacity: lightAlpha), dark: Color(white: dark / 255, opacity: darkAlpha))
        }
        self = switch nsColor {
        case .windowBackgroundColor: gray(246, 1, 40, 1)
        case .controlBackgroundColor: gray(255, 1, 30, 1)
        case .separatorColor: gray(0, 0.1, 255, 0.1)
        case .labelColor: .primary
        case .secondaryLabelColor: .secondary
        case .controlAccentColor: .accentColor
        default: Color(red: nsColor.redComponent, green: nsColor.greenComponent, blue: nsColor.blueComponent,
                       opacity: nsColor.alphaComponent)
        }
    }
}

extension Image {
    /// The image of AtomicKit, at its size (`SwiftUI.Image.init(nsImage:)`). One that is a template is drawn in the
    /// foreground color, and its description is said to the assistive technologies.
    public init(nsImage: AtomicKit.NSImage) {
        nonisolated(unsafe) let nsImage = nsImage
        self.init(_loaded: MainActor.assumeIsolated { WindowsNSImages.image(for: nsImage) })
        label = nsImage.accessibilityDescription.map { Text(verbatim: $0) }
    }
}
#endif
