import Foundation
@_spi(Host) import AtomicCore
#if canImport(CoreTransferable) && canImport(UniformTypeIdentifiers)
import CoreTransferable
import UniformTypeIdentifiers
#if os(macOS)
import AppKit
#endif

extension Image: Transferable {
    /// An image is shared as a PNG with the pixels it is drawn with.
    public static var transferRepresentation: some TransferRepresentation {
        DataRepresentation(exportedContentType: .png) { image in
            #if os(macOS)
            guard let data = await MainActor.run(body: { image._pngData }) else { throw CocoaError(.fileReadCorruptFile) }
            return data
            #else
            throw CocoaError(.featureUnsupported)
            #endif
        }
    }

    #if os(macOS)
    /// The image as AppKit has it.
    var _native: AppKit.NSImage? {
        switch storage {
        case let .system(name): AppKit.NSImage(systemSymbolName: name, accessibilityDescription: nil)
        case let .named(name, bundle):
            bundle.flatMap { Bundle(identifier: $0) ?? Bundle(path: $0) }?.image(forResource: name) ?? AppKit.NSImage(named: name)
        case let .loaded(image): AppKit.NSImage(data: image.data)
        }
    }

    private var _pngData: Data? {
        _native?.tiffRepresentation.flatMap(NSBitmapImageRep.init(data:))?.representation(using: .png, properties: [:])
    }
    #endif
}

/// What a share sheet shows of an item (`SwiftUI.SharePreview`).
public struct SharePreview<Image, Icon> where Image: Transferable, Icon: Transferable {
    let title: Text
    let image: Image?
    let icon: Icon?

    fileprivate init(_title: Text, image: Image?, icon: Icon?) {
        title = _title
        self.image = image
        self.icon = icon
    }

    public init(_ titleKey: LocalizedStringKey, image: Image, icon: Icon) {
        self.init(_title: Text(titleKey), image: image, icon: icon)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: Image, icon: Icon) {
        self.init(_title: Text(title), image: image, icon: icon)
    }

    @_disfavoredOverload
    public init(_ title: Text, image: Image, icon: Icon) { self.init(_title: title, image: image, icon: icon) }
}

extension SharePreview where Icon == Never {
    public init(_ titleKey: LocalizedStringKey, image: Image) { self.init(_title: Text(titleKey), image: image, icon: nil) }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, image: Image) { self.init(_title: Text(title), image: image, icon: nil) }

    @_disfavoredOverload
    public init(_ title: Text, image: Image) { self.init(_title: title, image: image, icon: nil) }
}

extension SharePreview where Image == Never {
    public init(_ titleKey: LocalizedStringKey, icon: Icon) { self.init(_title: Text(titleKey), image: nil, icon: icon) }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, icon: Icon) { self.init(_title: Text(title), image: nil, icon: icon) }

    @_disfavoredOverload
    public init(_ title: Text, icon: Icon) { self.init(_title: title, image: nil, icon: icon) }
}

extension SharePreview where Image == Never, Icon == Never {
    public init(_ titleKey: LocalizedStringKey) { self.init(_title: Text(titleKey), image: nil, icon: nil) }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S) { self.init(_title: Text(title), image: nil, icon: nil) }

    @_disfavoredOverload
    public init(_ title: Text) { self.init(_title: title, image: nil, icon: nil) }
}

/// What a share button hands over: the items, and the texts that go with them.
struct _SharedContent {
    var items: [(item: Any, title: String?, image: Any?)]
    var subject: String?
    var message: String?
}

#if os(macOS)
/// Opens the system's sharing menu where the click was.
@MainActor enum _Sharing {
    /// Takes the content instead of the system, in a test.
    static var presenter: ((_SharedContent) -> Void)?

    static func present(_ content: _SharedContent) {
        if let presenter { return presenter(content) }
        var items = content.items.map { entry -> Any in
            let item = native(entry.item)
            guard let title = entry.title else { return item }
            let image = (entry.image as? Image)?._native
            return NSPreviewRepresentingActivityItem(item: item, title: title, image: image, icon: image)
        }
        if let message = content.message { items.append(message as NSString) }
        let event = NSApp.currentEvent
        guard !items.isEmpty, let view = (event?.window ?? NSApp.keyWindow)?.contentView else { return }
        let point = view.convert(event?.locationInWindow ?? .zero, from: nil)
        let picker = NSSharingServicePicker(items: items)
        // The menu runs its own event loop, so it opens after the click has been handled.
        nonisolated(unsafe) let open = {
            picker.show(relativeTo: NSRect(x: point.x, y: point.y, width: 1, height: 1), of: view, preferredEdge: .minY)
        }
        RunLoop.main.perform { MainActor.assumeIsolated { open() } }
    }

    private static func native(_ item: Any) -> Any {
        switch item {
        case let url as URL: return url as NSURL
        case let string as String: return string as NSString
        case let image as Image: return image._native ?? NSImage()
        case let value as any Transferable & Sendable: return provider(carrying: value)
        default: return item
        }
    }
}
#endif

/// A button that offers the ways the system has to share something (`SwiftUI.ShareLink`).
public struct ShareLink<Data, PreviewImage, PreviewIcon, Label>: _RemoveGlobalActorIsolation, View
where Data: RandomAccessCollection, PreviewImage: Transferable, PreviewIcon: Transferable, Label: View, Data.Element: Transferable {
    let items: Data
    let subject: Text?
    let message: Text?
    let preview: ((Data.Element) -> SharePreview<PreviewImage, PreviewIcon>)?
    let label: Label

    fileprivate init(_items items: Data, _ subject: Text?, _ message: Text?,
                     _ preview: ((Data.Element) -> SharePreview<PreviewImage, PreviewIcon>)?, label: Label) {
        self.items = items
        self.subject = subject
        self.message = message
        self.preview = preview
        self.label = label
    }

    public init(items: Data, subject: Text? = nil, message: Text? = nil,
                preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>, @ViewBuilder label: () -> Label) {
        self.init(_items: items, subject, message, preview, label: label())
    }

    public init<I: Transferable>(item: I, subject: Text? = nil, message: Text? = nil,
                                 preview: SharePreview<PreviewImage, PreviewIcon>, @ViewBuilder label: () -> Label)
    where Data == CollectionOfOne<I> {
        self.init(_items: CollectionOfOne(item), subject, message, { _ in preview }, label: label())
    }

    var content: _SharedContent {
        _SharedContent(items: items.map { item in
            let preview = preview?(item)
            return (item, preview?.title.displayString, preview.flatMap { $0.image ?? $0.icon })
        }, subject: subject?.displayString, message: message?.displayString)
    }

    public var body: some View {
        Button {
            #if os(macOS)
            let content = self.content
            nonisolated(unsafe) let shared = content
            MainActor.assumeIsolated { _Sharing.present(shared) }
            #elseif os(Windows)
            let entries = self.content.items
            let shared: _SharedText
            if let only = entries.first, entries.count == 1 {
                shared = _WindowsShareFormat.shared(of: only.item, subject: subject?.displayString,
                                                    message: message?.displayString)
            } else {
                shared = _WindowsShareFormat.shared(of: entries.map(\.item), subject: subject?.displayString,
                                                    message: message?.displayString)
            }
            _Sharing.present(shared)
            #endif
        } label: {
            label
        }
    }
}

extension ShareLink where Label == DefaultShareLinkLabel {
    public init(items: Data, subject: Text? = nil, message: Text? = nil,
                preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>) {
        self.init(_items: items, subject, message, preview, label: DefaultShareLinkLabel())
    }

    public init<I: Transferable>(item: I, subject: Text? = nil, message: Text? = nil,
                preview: SharePreview<PreviewImage, PreviewIcon>) where Data == CollectionOfOne<I> {
        self.init(_items: CollectionOfOne(item), subject, message, { _ in preview }, label: DefaultShareLinkLabel())
    }

    public init(_ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil,
                preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>) {
        self.init(_items: items, subject, message, preview, label: DefaultShareLinkLabel(titleKey))
    }

    public init<I: Transferable>(_ titleKey: LocalizedStringKey, item: I, subject: Text? = nil, message: Text? = nil,
                preview: SharePreview<PreviewImage, PreviewIcon>) where Data == CollectionOfOne<I> {
        self.init(_items: CollectionOfOne(item), subject, message, { _ in preview }, label: DefaultShareLinkLabel(titleKey))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, items: Data, subject: Text? = nil, message: Text? = nil,
                preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>) {
        self.init(_items: items, subject, message, preview, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init<S: StringProtocol, I: Transferable>(_ title: S, item: I, subject: Text? = nil, message: Text? = nil,
                preview: SharePreview<PreviewImage, PreviewIcon>) where Data == CollectionOfOne<I> {
        self.init(_items: CollectionOfOne(item), subject, message, { _ in preview }, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init(_ title: Text, items: Data, subject: Text? = nil, message: Text? = nil,
                preview: @escaping (Data.Element) -> SharePreview<PreviewImage, PreviewIcon>) {
        self.init(_items: items, subject, message, preview, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init<I: Transferable>(_ title: Text, item: I, subject: Text? = nil, message: Text? = nil,
                preview: SharePreview<PreviewImage, PreviewIcon>) where Data == CollectionOfOne<I> {
        self.init(_items: CollectionOfOne(item), subject, message, { _ in preview }, label: DefaultShareLinkLabel(title))
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Data.Element == URL {
    public init(items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(_items: items, subject, message, nil, label: label())
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel, Data.Element == URL {
    public init(items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel())
    }

    public init(_ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel(titleKey))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init(_ title: Text, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel(title))
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Data.Element == String {
    public init(items: Data, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        self.init(_items: items, subject, message, nil, label: label())
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel, Data.Element == String {
    public init(items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel())
    }

    public init(_ titleKey: LocalizedStringKey, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel(titleKey))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init(_ title: Text, items: Data, subject: Text? = nil, message: Text? = nil) {
        self.init(_items: items, subject, message, nil, label: DefaultShareLinkLabel(title))
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never {
    public init(item: URL, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label)
    where Data == CollectionOfOne<URL> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: label())
    }

    public init(item: String, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label)
    where Data == CollectionOfOne<String> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: label())
    }
}

extension ShareLink where PreviewImage == Never, PreviewIcon == Never, Label == DefaultShareLinkLabel {
    public init(item: URL, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<URL> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel())
    }

    public init(_ titleKey: LocalizedStringKey, item: URL, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<URL> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel(titleKey))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, item: URL, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<URL> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init(_ title: Text, item: URL, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<URL> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel(title))
    }

    public init(item: String, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<String> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel())
    }

    public init(_ titleKey: LocalizedStringKey, item: String, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<String> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel(titleKey))
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, item: String, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<String> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel(title))
    }

    @_disfavoredOverload
    public init(_ title: Text, item: String, subject: Text? = nil, message: Text? = nil)
    where Data == CollectionOfOne<String> {
        self.init(_items: CollectionOfOne(item), subject, message, nil, label: DefaultShareLinkLabel(title))
    }
}
#endif

import Foundation
@_spi(Host) import AtomicCore

/// What a share button hands over on Windows: what is shared as text, and the address to open, with accompanying texts.
struct _SharedText: Equatable {
    var items: [String] = []
    var open: String?
    var subject: String?
    var message: String?

    /// Joins multiple shared items into a single clipboard payload so copying all items does not overwrite earlier ones.
    var clipboardString: String? {
        guard !items.isEmpty else { return nil }
        return items.joined(separator: "\n")
    }
}

enum _WindowsShareFormat {
    /// Extracts shareable text and an optional URL to open from `item`.
    static func shared(of item: some Any, subject: String?, message: String?) -> _SharedText {
        var items: [String] = []
        var open: String?
        if let string = item as? String {
            items = [string]
        } else if let attributed = item as? AttributedString {
            items = [String(attributed.characters)]
        } else if let data = item as? Data, let string = String(data: data, encoding: .utf8) {
            items = [string]
        } else if let url = item as? URL {
            items = [url.absoluteString]
            open = url.absoluteString
        } else if let strings = item as? [String] {
            items = strings
        } else if let urls = item as? [URL] {
            items = urls.map(\.absoluteString)
            open = urls.first?.absoluteString
        } else if let list = item as? [Any] {
            // A list of anything shares each of its items, keeping the first address to open.
            for element in list {
                let part = shared(of: element, subject: subject, message: message)
                items += part.items
                open = open ?? part.open
            }
        } else if !(item is Image), let convertible = item as? CustomStringConvertible {
            let text = convertible.description
            if !text.isEmpty { items = [text] }
        }
        return _SharedText(items: items, open: open, subject: subject, message: message)
    }
}

#if os(Windows)
import AtomicKit

@_silgen_name("GetCursorPos")
private func _GetCursorPos(_ point: UnsafeMutablePointer<_SharePoint>?) -> Int32

/// A point of the screen, as the API of Windows keeps it.
struct _SharePoint {
    var x: Int32 = 0
    var y: Int32 = 0
}

/// Opens the menu of sharing of Windows (`_Sharing` on the Mac): to copy what is shared to the clipboard, and to open
/// it, which takes the share to the app that reads it.
@MainActor enum _Sharing {
    static func present(_ content: _SharedText) {
        guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first else { return }
        var items: [WindowsMenuItem] = []
        if let subject = content.subject, !subject.isEmpty {
            var header = WindowsMenuItem(title: subject)
            header.kind = .header
            items.append(header)
        }
        if let clipboardText = content.clipboardString {
            let copy = WindowsMenuItem(title: "Copy") {
                Update.begin()
                NSPasteboard.general.clearContents()
                _ = NSPasteboard.general.setString(clipboardText, forType: .string)
                Update.end()
            }
            items.append(copy)
        }
        if let open = content.open, let url = URL(string: open) {
            let opener = WindowsMenuItem(title: "Open") {
                Update.begin()
                _ = NSWorkspace.shared.open(url)
                Update.end()
            }
            items.append(opener)
        }
        if let message = content.message, !message.isEmpty {
            items.append(.separator)
            var note = WindowsMenuItem(title: message)
            note.kind = .header
            items.append(note)
        }
        guard !items.isEmpty else { return }
        var where_ = _SharePoint()
        _GetCursorPos(&where_)
        let at = NSPoint(x: Double(where_.x) - window.screenFrame.origin.x,
                         y: Double(where_.y) - window.screenFrame.origin.y)
        WindowsMenu.popUp(items, at: at, in: window)
    }

    static func shared(of item: some Any, subject: String?, message: String?) -> _SharedText {
        _WindowsShareFormat.shared(of: item, subject: subject, message: message)
    }
}
#endif
