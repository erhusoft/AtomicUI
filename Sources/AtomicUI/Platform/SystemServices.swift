import Foundation
import Observation
import AtomicCoreTransferable
import AtomicUniformTypeIdentifiers
@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
/// The pasteboard of the system, with AppKit's API: AppKit's on the Mac and AtomicKit's on Windows, until AtomicKit is
/// AppKit on the Mac (K6).
typealias _Pasteboard = AppKit.NSPasteboard
#else
import AtomicKit
typealias _Pasteboard = AtomicKit.NSPasteboard
#endif

/// What the pasteboards hold, as item providers.
enum _Pasteboards {
    /// One for each item of `pasteboard`.
    static func providers(in pasteboard: _Pasteboard = .general) -> [NSItemProvider] {
        (pasteboard.pasteboardItems ?? []).map { item in
            let provider = NSItemProvider()
            for type in item.types {
                guard let data = item.data(forType: type) else { continue }
                provider.registerDataRepresentation(forTypeIdentifier: type.rawValue, visibility: .all) { done in
                    done(data, nil)
                    return nil
                }
            }
            return provider
        }
    }

    /// Those with something of one of `types`.
    static func providers(of types: [UTType], in pasteboard: _Pasteboard = .general) -> [NSItemProvider] {
        providers(in: pasteboard).filter { provider in
            types.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) }
        }
    }

    /// Whether there is something of one of `types`, without reading it.
    static func has(_ types: [UTType], in pasteboard: _Pasteboard = .general) -> Bool {
        (pasteboard.types ?? []).contains { found in
            UTType(found.rawValue).map { found in types.contains { found.conforms(to: $0) } } ?? false
        }
    }

    /// What `provider` has as `type`, waiting for it a little.
    static func data(of type: String, from provider: NSItemProvider) -> Data? {
        final class Loaded: @unchecked Sendable { var data: Data? }
        let loaded = Loaded(), done = DispatchSemaphore(value: 0)
        _ = provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
            loaded.data = data
            done.signal()
        }
        return done.wait(timeout: .now() + 2) == .success ? loaded.data : nil
    }

    /// Puts what `providers` carry on `pasteboard` and waits for it, as those who ask for it need it at once.
    static func write(_ providers: [NSItemProvider], to pasteboard: _Pasteboard) -> Bool {
        final class Loaded: @unchecked Sendable {
            let lock = NSLock()
            var data: [(type: String, item: Int, data: Data)] = []
            var left = 0
        }
        let loaded = Loaded()
        loaded.left = providers.reduce(0) { $0 + $1.registeredTypeIdentifiers.count }
        for (index, provider) in providers.enumerated() {
            for type in provider.registeredTypeIdentifiers {
                provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
                    loaded.lock.lock()
                    if let data { loaded.data.append((type, index, data)) }
                    loaded.left -= 1
                    loaded.lock.unlock()
                }
            }
        }
        func isDone() -> Bool {
            loaded.lock.lock()
            defer { loaded.lock.unlock() }
            return loaded.left == 0
        }
        let limit = Date(timeIntervalSinceNow: 2)
        while !isDone(), Date() < limit { RunLoop.current.run(mode: .default, before: Date(timeIntervalSinceNow: 0.01)) }
        loaded.lock.lock()
        defer { loaded.lock.unlock() }
        let items = providers.indices.compactMap { index -> NSPasteboardItem? in
            let mine = loaded.data.filter { $0.item == index }
            guard !mine.isEmpty else { return nil }
            let item = NSPasteboardItem()
            for part in mine { item.setData(part.data, forType: .init(part.type)) }
            return item
        }
        guard !items.isEmpty else { return false }
        pasteboard.clearContents()
        return pasteboard.writeObjects(items)
    }
}

// MARK: - Services

/// What the views with the keyboard give to the services of other apps, and take from them.
struct _Services {
    struct Export {
        let types: [UTType]
        let make: () -> [NSItemProvider]
        let edit: (([NSItemProvider]) -> Bool)?
    }

    struct Import {
        let types: [UTType]
        let take: ([NSItemProvider]) -> Bool
    }

    var exports: [Export] = []
    var imports: [Import] = []

    /// The type a service names, which may be by the name AppKit gave it before there were identifiers.
    static func type(_ type: _Pasteboard.PasteboardType) -> UTType? {
        switch type.rawValue {
        case "NSStringPboardType": .utf8PlainText
        case "NSFilenamesPboardType": .fileURL
        case "NSURLPboardType": .url
        case "NeXT Rich Text Format v1.0 pasteboard type": .rtf
        case "NeXT TIFF v4.0 pasteboard type": .tiff
        default: UTType(type.rawValue)
        }
    }

    static func matches(_ type: _Pasteboard.PasteboardType, _ types: [UTType]) -> Bool {
        guard let type = Self.type(type) else { return false }
        return types.contains { type.conforms(to: $0) || $0.conforms(to: type) }
    }

    func export(for type: _Pasteboard.PasteboardType) -> Export? {
        exports.first { Self.matches(type, $0.types) }
    }

    func canTake(_ type: _Pasteboard.PasteboardType) -> Bool {
        imports.contains { Self.matches(type, $0.types) }
            || exports.contains { $0.edit != nil && Self.matches(type, $0.types) }
    }

    /// Hands what a service left to who takes it: first to the view whose own things were changed.
    func take(_ pasteboard: _Pasteboard) -> Bool {
        for export in exports {
            guard let edit = export.edit else { continue }
            let found = _Pasteboards.providers(of: export.types, in: pasteboard)
            if !found.isEmpty, edit(found) { return true }
        }
        for one in imports {
            let found = _Pasteboards.providers(of: one.types, in: pasteboard)
            if !found.isEmpty, one.take(found) { return true }
        }
        return false
    }
}

/// The types the app has said it knows. The system only offers the services that take or give one of them.
@MainActor enum _ServiceTypes {
    private static var given: Set<_Pasteboard.PasteboardType> = []
    private static var taken: Set<_Pasteboard.PasteboardType> = []

    static func add(_ services: _Services) {
        func names(_ types: [UTType]) -> [_Pasteboard.PasteboardType] { types.map { .init($0.identifier) } }
        // Every field with a selection has text to give, and takes it back.
        let gives = Set(names(services.exports.flatMap(\.types)) + [.string])
        let takes = Set(names(services.imports.flatMap(\.types))
            + names(services.exports.filter { $0.edit != nil }.flatMap(\.types)) + [.string])
        guard !gives.isSubset(of: given) || !takes.isSubset(of: taken) else { return }
        given.formUnion(gives)
        taken.formUnion(takes)
        NSApplication.shared.registerServicesMenuSendTypes(Array(gives), returnTypes: Array(takes))
    }
}

struct _ServicesKey: PreferenceKey {
    static var defaultValue: _Services { _Services() }

    static func reduce(value: inout _Services, nextValue: () -> _Services) {
        let next = nextValue()
        value.exports += next.exports
        value.imports += next.imports
    }
}

private struct ServicesModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let change: (inout _Services) -> Void
    @State private var hasKeyboard = false

    func body(content: Content) -> some View {
        let hasKeyboard = hasKeyboard
        content
            ._onFocusWithin { self.hasKeyboard = $0 }
            .transformPreference(_ServicesKey.self) { if hasKeyboard { change(&$0) } }
    }
}

nonisolated extension View {
    /// Gives these items to the services of other apps while this view or one inside has the keyboard
    /// (`SwiftUI.View.exportsItemProviders(_:onExport:)`).
    nonisolated public func exportsItemProviders(
        _ contentTypes: [UTType], onExport: @escaping () -> [NSItemProvider]
    ) -> some View {
        modifier(ServicesModifier { $0.exports.append(.init(types: contentTypes, make: onExport, edit: nil)) })
    }

    /// The same, and takes back what a service made of them (`SwiftUI.View.exportsItemProviders(_:onExport:onEdit:)`).
    nonisolated public func exportsItemProviders(
        _ contentTypes: [UTType], onExport: @escaping () -> [NSItemProvider], onEdit: @escaping ([NSItemProvider]) -> Bool
    ) -> some View {
        modifier(ServicesModifier { $0.exports.append(.init(types: contentTypes, make: onExport, edit: onEdit)) })
    }

    /// Takes items from the services of other apps, such as a photo of a phone, while this view or one inside has the
    /// keyboard (`SwiftUI.View.importsItemProviders(_:onImport:)`).
    nonisolated public func importsItemProviders(
        _ contentTypes: [UTType], onImport: @escaping ([NSItemProvider]) -> Bool
    ) -> some View {
        modifier(ServicesModifier { $0.imports.append(.init(types: contentTypes, take: onImport)) })
    }

    /// Gives these values to the services of other apps (`SwiftUI.View.exportableToServices(_:)`).
    nonisolated public func exportableToServices<T: Transferable>(_ payload: @autoclosure @escaping () -> [T]) -> some View {
        exportsItemProviders(exportedTypes(of: T.self)) { payload().map { provider(carrying: $0) } }
    }

    /// The same, and takes back what a service made of them (`SwiftUI.View.exportableToServices(_:onEdit:)`).
    nonisolated public func exportableToServices<T: Transferable>(
        _ payload: @autoclosure @escaping () -> [T], onEdit: @escaping ([T]) -> Bool
    ) -> some View {
        exportsItemProviders(exportedTypes(of: T.self), onExport: { payload().map { provider(carrying: $0) } },
                             onEdit: takingValues(onEdit))
    }

    /// Takes values from the services of other apps (`SwiftUI.View.importableFromServices(for:action:)`).
    nonisolated public func importableFromServices<T: Transferable>(
        for payloadType: T.Type = T.self, action: @escaping ([T]) -> Bool
    ) -> some View {
        importsItemProviders(contentTypes(of: T.self), onImport: takingValues(action))
    }
}

/// Reads the values of the items before `action` takes them. They are read after the service ends, so it is told that
/// they were taken.
private func takingValues<T: Transferable>(_ action: @escaping ([T]) -> Bool) -> ([NSItemProvider]) -> Bool {
    let action = _Unchecked(value: action)
    return { providers in
        load(T.self, from: providers) { values in if !values.isEmpty { _ = action.value(values) } }
        return !providers.isEmpty
    }
}

// MARK: - PasteButton

/// Tells when the general pasteboard changes, as far as this app can know: whenever something happens in it.
@MainActor @Observable final class _PasteboardWatch {
    static let shared = _PasteboardWatch()

    private(set) var changes = _Pasteboard.general.changeCount

    private init() {
        for name in [NSApplication.didUpdateNotification, NSApplication.didBecomeActiveNotification] {
            NotificationCenter.default.addObserver(forName: name, object: nil, queue: nil) { _ in
                MainActor.assumeIsolated {
                    let watch = _PasteboardWatch.shared, now = _Pasteboard.general.changeCount
                    if now != watch.changes { watch.changes = now }
                }
            }
        }
    }
}

/// A button that hands over what is on the pasteboard. It can only be pressed when there is something of its types
/// (`SwiftUI.PasteButton`).
@MainActor @preconcurrency public struct PasteButton: View {
    private let types: [UTType]
    private let paste: ([NSItemProvider]) -> Void

    public init(supportedContentTypes: [UTType], payloadAction: @escaping ([NSItemProvider]) -> Void) {
        types = supportedContentTypes
        paste = payloadAction
    }

    /// Hands over what `validator` makes of the items, or nothing when it makes none.
    public init<Payload>(supportedContentTypes: [UTType], validator: @escaping ([NSItemProvider]) -> Payload?,
                         payloadAction: @escaping (Payload) -> Void) {
        self.init(supportedContentTypes: supportedContentTypes) { if let payload = validator($0) { payloadAction(payload) } }
    }

    public init<T: Transferable>(payloadType: T.Type, onPaste: @escaping ([T]) -> Void) {
        let done = _Unchecked(value: onPaste)
        self.init(supportedContentTypes: contentTypes(of: T.self)) { providers in
            load(T.self, from: providers) { if !$0.isEmpty { done.value($0) } }
        }
    }

    @_disfavoredOverload
    public init(supportedTypes: [String], payloadAction: @escaping ([NSItemProvider]) -> Void) {
        self.init(supportedContentTypes: supportedTypes.map { UTType($0) ?? UTType(importedAs: $0) }, payloadAction: payloadAction)
    }

    @_disfavoredOverload
    public init<Payload>(supportedTypes: [String], validator: @escaping ([NSItemProvider]) -> Payload?,
                         payloadAction: @escaping (Payload) -> Void) {
        self.init(supportedContentTypes: supportedTypes.map { UTType($0) ?? UTType(importedAs: $0) }, validator: validator,
                  payloadAction: payloadAction)
    }

    public var body: some View {
        // Reading it here makes the button again when the pasteboard changes.
        _ = _PasteboardWatch.shared.changes
        let types = types, paste = paste
        return Button {
            let found = _Pasteboards.providers(of: types)
            if !found.isEmpty { paste(found) }
        } label: {
            AtomicUI.Label("Paste", systemImage: "doc.on.clipboard")
        }
        .disabled(!_Pasteboards.has(types))
    }
}
