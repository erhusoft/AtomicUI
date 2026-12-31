// What the apps use of opened addresses, the clipboard and AppKit, for the systems without them.
#if !canImport(Darwin)
import AtomicGraphics
import AtomicKit
@_spi(Host) import AtomicRender
@_spi(Host) import AtomicCore
import Foundation
#if os(Windows)
import Observation
#endif

// MARK: - Opening addresses

nonisolated extension View {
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
