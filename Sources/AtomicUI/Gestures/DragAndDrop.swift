#if canImport(CoreTransferable) && canImport(UniformTypeIdentifiers)
import Foundation
import struct AtomicGraphics.CGPoint
@_exported import CoreTransferable
import UniformTypeIdentifiers
import class AtomicKit.NSPasteboard
@_spi(Host) import AtomicCore

// MARK: - Payloads

/// The item providers of what is dragged: those a drag carries, and one for each value that can be shared.
func itemProviders(of payload: _DragPayload) -> [NSItemProvider] {
    payload.items.compactMap { item in
        if let provider = item as? NSItemProvider { return provider }
        if let value = item as? any Transferable & Sendable { return provider(for: value) }
        return nil
    }
}

private func provider<T: Transferable & Sendable>(for value: T) -> NSItemProvider {
    let provider = NSItemProvider()
    provider.register(value)
    return provider
}

/// The providers among `providers` with an item of one of `types`.
private func providers(_ providers: [NSItemProvider], conformingTo types: [UTType]) -> [NSItemProvider] {
    providers.filter { provider in types.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) } }
}

/// The types a value of `T` can be read from.
private func contentTypes<T: Transferable>(of type: T.Type) -> [UTType] {
    if #available(macOS 15.2, *) { return T.importedContentTypes() }
    switch type {
    case is String.Type: return [.utf8PlainText]
    case is URL.Type: return [.url, .fileURL]
    default: return [.data]
    }
}

/// Reads a value of `T` from each provider that has one, then hands them to `done` on the main actor.
private func load<T: Transferable>(_ type: T.Type, from providers: [NSItemProvider], done: @escaping @MainActor ([T]) -> Void) {
    guard !providers.isEmpty else { return }
    let results = LoadResults<T>(providers.count)
    for (index, provider) in providers.enumerated() {
        _ = provider.loadTransferable(type: T.self) { result in
            results.lock.lock()
            if case let .success(value) = result { results.values[index] = value }
            results.left -= 1
            let finished = results.left == 0
            results.lock.unlock()
            guard finished else { return }
            let values = results.values.sorted { $0.key < $1.key }.map(\.value)
            DispatchQueue.main.async { MainActor.assumeIsolated { done(values) } }
        }
    }
}

/// The values read so far from dropped items, and how many are still being read.
private final class LoadResults<T>: @unchecked Sendable {
    let lock = NSLock()
    var values: [Int: T] = [:]
    var left: Int

    init(_ count: Int) {
        left = count
    }
}

// MARK: - Drag sources

extension View {
    /// Lets this view be dragged, carrying `payload` (`SwiftUI.View.draggable(_:)`).
    nonisolated public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some View {
        _onDragSource { _DragPayload(items: [payload()]) }
    }

    /// Lets this view be dragged, carrying `payload`. The preview is not drawn yet
    /// (`SwiftUI.View.draggable(_:preview:)`).
    nonisolated public func draggable<V: View, T: Transferable>(
        _ payload: @autoclosure @escaping () -> T, @ViewBuilder preview: () -> V
    ) -> some View {
        _onDragSource { _DragPayload(items: [payload()]) }
    }

    /// Lets this view be dragged, carrying what `data` provides (`SwiftUI.View.onDrag(_:)`).
    nonisolated public func onDrag(_ data: @escaping () -> NSItemProvider) -> some View {
        _onDragSource { _DragPayload(items: [data()]) }
    }

    /// Lets this view be dragged, carrying what `data` provides. The preview is not drawn yet
    /// (`SwiftUI.View.onDrag(_:preview:)`).
    nonisolated public func onDrag<V: View>(
        _ data: @escaping () -> NSItemProvider, @ViewBuilder preview: () -> V
    ) -> some View {
        onDrag(data)
    }
}

// MARK: - Drop destinations

extension View {
    /// Takes the values of `T` dropped on this view (`SwiftUI.View.dropDestination(for:action:isTargeted:)`).
    ///
    /// Values dragged in this window arrive at once; those from other apps once they are read.
    nonisolated public func dropDestination<T: Transferable>(
        for payloadType: T.Type = T.self,
        action: @escaping (_ items: [T], _ location: AtomicGraphics.CGPoint.PlatformValue) -> Bool,
        isTargeted: @escaping (Bool) -> Void = { _ in }
    ) -> some View {
        let types = contentTypes(of: T.self)
        return _onDropTarget(_DropTarget(
            types: types.map(\.identifier),
            accepts: { payload in
                payload.items.contains { $0 is T } || !providers(itemProviders(of: payload), conformingTo: types).isEmpty
            },
            targeted: isTargeted,
            moved: { _ in },
            perform: { payload, point in
                let location = point.graphicsPoint.platformValue
                let values = payload.items.compactMap { $0 as? T }
                if !values.isEmpty { return action(values, location) }
                nonisolated(unsafe) let action = action
                load(T.self, from: providers(itemProviders(of: payload), conformingTo: types)) { values in
                    if !values.isEmpty { _ = action(values, location) }
                }
                return true
            }))
    }

    /// Takes the item providers of what is dropped on this view when they have one of `supportedContentTypes`
    /// (`SwiftUI.View.onDrop(of:isTargeted:perform:)`).
    nonisolated public func onDrop(
        of supportedContentTypes: [UTType], isTargeted: Binding<Bool>?,
        perform action: @escaping (_ providers: [NSItemProvider]) -> Bool
    ) -> some View {
        onDrop(of: supportedContentTypes, isTargeted: isTargeted) { providers, _ in action(providers) }
    }

    /// Takes the item providers of what is dropped on this view, and where, when they have one of
    /// `supportedContentTypes` (`SwiftUI.View.onDrop(of:isTargeted:perform:)`).
    nonisolated public func onDrop(
        of supportedContentTypes: [UTType], isTargeted: Binding<Bool>?,
        perform action: @escaping (_ providers: [NSItemProvider], _ location: AtomicGraphics.CGPoint.PlatformValue) -> Bool
    ) -> some View {
        _onDropTarget(_DropTarget(
            types: supportedContentTypes.map(\.identifier),
            accepts: { !providers(itemProviders(of: $0), conformingTo: supportedContentTypes).isEmpty },
            targeted: { isTargeted?.wrappedValue = $0 },
            moved: { _ in },
            perform: { payload, point in
                action(providers(itemProviders(of: payload), conformingTo: supportedContentTypes),
                       point.graphicsPoint.platformValue)
            }))
    }

    /// Lets `delegate` follow and take what is dragged over this view when it has one of `supportedContentTypes`
    /// (`SwiftUI.View.onDrop(of:delegate:)`).
    nonisolated public func onDrop(of supportedContentTypes: [UTType], delegate: any DropDelegate) -> some View {
        let session = DropDelegateSession()
        func info() -> DropInfo {
            DropInfo(location: session.location.platformValue, providers: itemProviders(of: session.payload))
        }
        return _onDropTarget(_DropTarget(
            types: supportedContentTypes.map(\.identifier),
            accepts: { payload in
                guard !providers(itemProviders(of: payload), conformingTo: supportedContentTypes).isEmpty else { return false }
                session.payload = payload
                return true
            },
            targeted: { over in
                if !over && session.entered {
                    session.entered = false
                    delegate.dropExited(info: info())
                }
            },
            moved: { point in
                session.location = point.graphicsPoint
                if !session.entered {
                    session.entered = true
                    delegate.dropEntered(info: info())
                }
                _ = delegate.dropUpdated(info: info())
            },
            perform: { payload, point in
                session.payload = payload
                session.location = point.graphicsPoint
                guard delegate.validateDrop(info: info()) else { return false }
                return delegate.performDrop(info: info())
            }))
    }
}

/// What a drop delegate's view knows of the drag over it.
private final class DropDelegateSession: @unchecked Sendable {
    var payload = _DragPayload(items: [])
    var location = AtomicGraphics.CGPoint.zero
    var entered = false
}

// MARK: - Drags from other apps

/// What another app drags, as providers that hand out each type of each item on the pasteboard.
func dragPayload(from pasteboard: AtomicKit.NSPasteboard) -> _DragPayload {
    let providers = (pasteboard.pasteboardItems ?? []).map { item -> NSItemProvider in
        let provider = NSItemProvider()
        for type in item.types {
            guard let data = item.data(forType: type) else { continue }
            provider.registerDataRepresentation(forTypeIdentifier: type.rawValue, visibility: .all) { completion in
                completion(data, nil)
                return nil
            }
        }
        return provider
    }
    return _DragPayload(items: providers)
}
#endif
