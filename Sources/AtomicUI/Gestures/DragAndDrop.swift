#if canImport(CoreTransferable) && canImport(UniformTypeIdentifiers)
import Foundation
import struct AtomicGraphics.CGPoint
@_exported import CoreTransferable
import AtomicUniformTypeIdentifiers
import class AtomicKit.NSPasteboard
@_spi(Host) import AtomicCore

// MARK: - Payloads

/// The item providers of what is dragged: those a drag carries, and one for each value that can be shared.
func itemProviders(of payload: _DragPayload) -> [NSItemProvider] {
    payload.items.compactMap { item in
        if let provider = item as? NSItemProvider { return provider }
        if let value = item as? any Transferable { return provider(for: value) }
        return nil
    }
}

func provider(carrying value: any Transferable) -> NSItemProvider { provider(for: value) }

private func provider<T: Transferable>(for value: T) -> NSItemProvider {
    let provider = NSItemProvider(), carried = _Unchecked(value: value)
    provider.register(carried.value)
    return provider
}

/// The types a value of `T` can be written as.
func exportedTypes<T: Transferable>(of type: T.Type) -> [UTType] {
    if #available(macOS 15.2, *) { return T.exportedContentTypes() }
    return contentTypes(of: type)
}

/// The providers among `providers` with an item of one of `types`.
private func providers(_ providers: [NSItemProvider], conformingTo types: [UTType]) -> [NSItemProvider] {
    providers.filter { provider in types.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) } }
}

/// The types a value of `T` can be read from.
func contentTypes<T: Transferable>(of type: T.Type) -> [UTType] {
    if #available(macOS 15.2, *) { return T.importedContentTypes() }
    switch type {
    case is String.Type: return [.utf8PlainText]
    case is URL.Type: return [.url, .fileURL]
    default: return [.data]
    }
}

/// Reads a value of `T` from each provider that has one, then hands them to `done` on the main actor.
func load<T: Transferable>(_ type: T.Type, from providers: [NSItemProvider], done: @escaping @MainActor ([T]) -> Void) {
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

nonisolated extension View {
    /// Lets this view be dragged, carrying `payload` (`SwiftUI.View.draggable(_:)`).
    nonisolated public func draggable<T: Transferable>(_ payload: @autoclosure @escaping () -> T) -> some View {
        modifier(_DraggableModifier(preview: nil) { [payload()] })
    }

    /// Lets this view be dragged, carrying `payload`, while `preview` follows the pointer in its place
    /// (`SwiftUI.View.draggable(_:preview:)`).
    nonisolated public func draggable<V: View, T: Transferable>(
        _ payload: @autoclosure @escaping () -> T, @ViewBuilder preview: () -> V
    ) -> some View {
        modifier(_DraggableModifier(preview: AnyView(preview())) { [payload()] })
    }

    /// Lets this view be dragged, carrying what `data` provides (`SwiftUI.View.onDrag(_:)`).
    nonisolated public func onDrag(_ data: @escaping () -> NSItemProvider) -> some View {
        _onDragSource { _DragPayload(items: [data()]) }
    }

    /// Lets this view be dragged, carrying what `data` provides, while `preview` follows the pointer in its place
    /// (`SwiftUI.View.onDrag(_:preview:)`).
    nonisolated public func onDrag<V: View>(
        _ data: @escaping () -> NSItemProvider, @ViewBuilder preview: () -> V
    ) -> some View {
        _onDragSource(preview: AnyView(preview())) { _DragPayload(items: [data()]) }
    }
}

nonisolated extension View {
    /// Lets this view be dragged, carrying what `action` provides, when it provides something and the view is in a list, as
    /// in SwiftUI (`SwiftUI.View.itemProvider(_:)`).
    nonisolated public func itemProvider(_ action: (() -> NSItemProvider?)?) -> some View {
        modifier(_ItemProviderModifier(action: action))
    }
}

struct _DraggableModifier: _RemoveGlobalActorIsolation, ViewModifier, _RowDragging {
    let preview: AnyView?
    let payload: () -> [Any]
    @Environment(\._rowDragParts) private var parts

    var _dragged: [Any] { payload() }

    func body(content: Content) -> some View {
        content.environment(\._rowDragParts, max(0, parts - 1))
            ._onDragSource(preview: preview, isInRow: parts > 0) { _DragPayload(items: payload()) }
    }
}

private struct _ItemProviderModifier: _RemoveGlobalActorIsolation, ViewModifier, _RowDragging {
    let action: (() -> NSItemProvider?)?
    @Environment(\._formLayout) private var layout
    @Environment(\._rowDragParts) private var parts

    var _dragged: [Any] { action?().map { [$0] } ?? [] }

    func body(content: Content) -> some View {
        let content = content.environment(\._rowDragParts, max(0, parts - 1))
        if let action, layout == .listRow {
            content._onDragSource(isInRow: parts > 0) { _DragPayload(items: action().map { [$0] } ?? []) }
        } else {
            content
        }
    }
}


// MARK: - Drop destinations

nonisolated extension View {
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
        modifier(_DropDelegateModifier(types: supportedContentTypes, delegate: delegate))
    }
}

/// Follows a drag for a drop delegate. What it knows of the drag is kept across renders, since the delegate often
/// changes what is drawn while the drag is over the view.
private struct _DropDelegateModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let types: [UTType]
    let delegate: any DropDelegate
    @State private var session = DropDelegateSession()

    func body(content: Content) -> some View {
        let session = session, types = types
        session.delegate = delegate
        // The host delivers drags on the main actor, where the delegate belongs.
        return content._onDropTarget(_DropTarget(
            types: types.map(\.identifier),
            accepts: { payload in !providers(itemProviders(of: payload), conformingTo: types).isEmpty && session.follow(payload) },
            targeted: { over in if !over { MainActor.assumeIsolated { session.leave() } } },
            moved: { point in MainActor.assumeIsolated { session.move(to: point) } },
            perform: { payload, point in
                _ = session.follow(payload)
                return MainActor.assumeIsolated { session.drop(at: point) }
            }))
    }
}

/// What a drop delegate's view knows of the drag over it.
private final class DropDelegateSession: _Replaceable, @unchecked Sendable {
    private enum State { case away, entered, refused }

    var delegate: (any DropDelegate)?
    private var payload = _DragPayload(items: [])
    private var location = AtomicGraphics.CGPoint.zero
    private var state = State.away

    var _isReplaceable: Bool { state == .away }

    private var info: DropInfo { DropInfo(location: location.platformValue, providers: itemProviders(of: payload)) }

    func follow(_ payload: _DragPayload) -> Bool {
        self.payload = payload
        return true
    }

    @MainActor func move(to point: LayoutPoint) {
        location = point.graphicsPoint
        if state == .away {
            // A drag it does not want tells it nothing more until it comes back.
            guard delegate?.validateDrop(info: info) == true else {
                state = .refused
                return
            }
            state = .entered
            delegate?.dropEntered(info: info)
        }
        if state == .entered { _ = delegate?.dropUpdated(info: info) }
    }

    @MainActor func leave() {
        let entered = state == .entered
        state = .away
        if entered { delegate?.dropExited(info: info) }
    }

    @MainActor func drop(at point: LayoutPoint) -> Bool {
        location = point.graphicsPoint
        guard state != .refused, let delegate, delegate.validateDrop(info: info) else { return false }
        return delegate.performDrop(info: info)
    }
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
