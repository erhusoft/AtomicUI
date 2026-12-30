#if os(macOS)
import AppKit
import enum AtomicGraphics.MacBitmapRenderer
import UniformTypeIdentifiers
@_spi(Host) import AtomicCore

/// Takes what is dragged from a view to other views and apps, as the source of a drag of the system.
final class _DragCarrier: NSObject, NSDraggingSource {
    /// Says that the drag comes from the app, for the views that take what other apps could not read.
    static let type = NSPasteboard.PasteboardType("com.atomicui.drag")

    let payload: _DragPayload
    /// Whether it takes rows of a list, which move inside the app and are copied outside.
    let isOfRows: Bool
    var onEnd: () -> Void = {}

    init(_ payload: _DragPayload, isOfRows: Bool) {
        self.payload = payload
        self.isOfRows = isOfRows
    }

    /// What goes on the pasteboard of the drag for something that is dragged. Its data is made when someone asks for it.
    static func pasteboardItem(for payload: _DragPayload) -> NSPasteboardItem {
        let item = NSPasteboardItem(), data = _DraggedData(payload)
        if !data.types.isEmpty { item.setDataProvider(data, forTypes: data.types) }
        item.setData(Data(), forType: type)
        return item
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation {
        !isOfRows ? .every : context == .withinApplication ? .move : .copy
    }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) { onEnd() }
}

/// Hands out what is dragged in each of its types.
private final class _DraggedData: NSObject, NSPasteboardItemDataProvider {
    private var providers: [NSPasteboard.PasteboardType: NSItemProvider] = [:]
    private(set) var types: [NSPasteboard.PasteboardType] = []

    init(_ payload: _DragPayload) {
        for provider in itemProviders(of: payload) {
            for type in provider.registeredTypeIdentifiers.map({ NSPasteboard.PasteboardType($0) }) where providers[type] == nil {
                providers[type] = provider
                types.append(type)
            }
        }
    }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        guard let provider = providers[type], let data = _Pasteboards.data(of: type.rawValue, from: provider) else { return }
        item.setData(data, forType: type)
    }
}

/// Draws the view given as the preview of a drag.
@MainActor enum _DragPreviewPicture {
    /// The picture of `view` at the size it takes when it is offered that of the dragged view, or `nil` when it draws nothing.
    static func image(of view: AnyView, in environment: EnvironmentValues, appearance: NSAppearance, offering size: LayoutSize,
                      scale: CGFloat) -> CGImage? {
        let hosting = NSHostingView(unsized: view.transformEnvironment(\.self) { $0 = environment })
        hosting.imageScale = scale
        hosting.appearance = appearance
        let taken = hosting.sizeThatFits(in: ProposedViewSize(width: CGFloat(size.width), height: CGFloat(size.height)))
        guard taken.width > 0, taken.height > 0 else { return nil }
        hosting.frame = NSRect(origin: .zero, size: NSSize(width: taken.width, height: taken.height))
        hosting.layout()
        return MacBitmapRenderer.image(size: .init(width: taken.width, height: taken.height), scale: Double(scale), opaque: false) { context in
            let outer = NSGraphicsContext.current
            NSGraphicsContext.current = NSGraphicsContext(cgContext: context, flipped: true)
            hosting.draw(hosting.bounds)
            NSGraphicsContext.current = outer
        }
    }
}
#endif

#if os(Windows)
import Foundation
import CAtomicKitWin
@_spi(Host) import AtomicCore

// ── Los payloads de los drags de esta app, mientras un drag de OLE los lleva ──
@MainActor final class WindowsDragPayloads {
    static let shared = WindowsDragPayloads()
    private var map: [UInt64: _DragPayload] = [:]
    private var next = UInt64(1)

    func register(_ payload: _DragPayload) -> UInt64 {
        let id = next
        next += 1
        map[id] = payload
        return id
    }

    func payload(of id: UInt64) -> _DragPayload? { map[id] }

    func release(_ id: UInt64) { map[id] = nil }
}

/// The phases of a drag over the window.
enum WindowsDragPhase {
    case entered, over, left, dropped
}

/// The payload of a drag over the window: the one of this app by its id, or the text of another app.
@MainActor private func payloadOfWindowsDrop(_ payloadId: UInt64, _ text: String?) -> _DragPayload {
    if payloadId != 0 { return WindowsDragPayloads.shared.payload(of: payloadId) ?? _DragPayload(items: []) }
    return _DragPayload(items: text.map { [$0] } ?? [])
}

// ── El drag de una ventana de AtomicUI por OLE ─────────────────────────────
extension NSHostingView {
    /// Lo que el motor pide cuando un drag comienza en una vista: lo toma OLE, que lleva el id del payload en el
    /// formato privado de la app, y el texto de lo que se arrastra para las apps de fuera.
    func carryWindowsDrag(_ session: _DragSession) -> Bool {
        guard let window, let hwnd = window.hwnd else { return false }
        let id = WindowsDragPayloads.shared.register(session.payload)
        let text = session.payload.items.compactMap { item -> String? in
            if let string = item as? String { return string }
            if let data = item as? Data { return String(data: data, encoding: .utf8) }
            if let url = item as? URL { return url.absoluteString }
            return nil
        }.joined(separator: "\n")
        let hwndKey = UInt(bitPattern: hwnd)
        let carriedText = text.isEmpty ? nil : text
        // DoDragDrop corre su propio bucle modal: lo lanzamos fuera de graphHost.send(.move) igual que AppKit.
        DispatchQueue.main.async {
            MainActor.assumeIsolated {
                defer { WindowsDragPayloads.shared.release(id) }
                _ = WindowsDnDRouter.shared.beginDrag(hwnd: hwndKey, payloadId: id, text: carriedText)
            }
        }
        return true
    }

    /// Registers the window as a drop target of OLE, with what its views decide.
    func registerWindowsDropTarget() {
        guard let window, window.contentView === self, let hwnd = window.hwnd else {
            unregisterWindowsDropTarget()
            return
        }
        let key = UInt(bitPattern: hwnd)
        if let previous = windowsRegisteredDropHwnd, previous != key {
            WindowsDnDRouter.shared.unregister(hwnd: previous)
        }
        windowsRegisteredDropHwnd = key
        WindowsDnDRouter.shared.register(hwnd: key, handler: .init(
            enter: { [weak self] x, y, payloadId, text in
                self?.windowsDragOver(.entered, at: NSPoint(x: CGFloat(x), y: CGFloat(y)), payloadId: payloadId, text: text) == true ? 1 : 0
            },
            over: { [weak self] x, y, payloadId, text in
                self?.windowsDragOver(.over, at: NSPoint(x: CGFloat(x), y: CGFloat(y)), payloadId: payloadId, text: text) == true ? 1 : 0
            },
            leave: { [weak self] in self?.windowsDragLeft() },
            drop: { [weak self] x, y, payloadId, text in
                self?.windowsDropped(at: NSPoint(x: CGFloat(x), y: CGFloat(y)), payloadId: payloadId, text: text)
            }))
    }

    /// Takes the registration of the drop target away.
    func unregisterWindowsDropTarget() {
        if let previous = windowsRegisteredDropHwnd {
            windowsRegisteredDropHwnd = nil
            WindowsDnDRouter.shared.unregister(hwnd: previous)
        } else if let window, window.contentView === self, let hwnd = window.hwnd {
            WindowsDnDRouter.shared.unregister(hwnd: UInt(bitPattern: hwnd))
        }
    }

    /// A drag entered or moves over the window: returns whether a target takes it.
    func windowsDragOver(_ phase: WindowsDragPhase, at point: NSPoint, payloadId: UInt64, text: String?) -> Bool {
        Update.begin()
        let accepted = deliverWindowsDrag(phase, at: point, payloadId: payloadId, text: text)
        Update.end()
        renderPass()
        needsDisplay = true
        return accepted
    }

    /// The drag left the window.
    func windowsDragLeft() {
        Update.begin()
        _ = deliverWindowsDrag(.left, at: nil, payloadId: 0, text: nil)
        Update.end()
        renderPass()
        needsDisplay = true
    }

    /// Something was dropped on the window.
    func windowsDropped(at point: NSPoint, payloadId: UInt64, text: String?) {
        Update.begin()
        _ = deliverWindowsDrag(.dropped, at: point, payloadId: payloadId, text: text)
        Update.end()
        renderPass()
        needsDisplay = true
    }

    /// Puts the drag through the drop targets of the views. The point of the callbacks is on the screen; what the
    /// views see is in their own coordinates.
    private func deliverWindowsDrag(_ phase: WindowsDragPhase, at point: NSPoint?,
                                    payloadId: UInt64, text: String?) -> Bool {
        guard let window, let graphHost else { return phase == .left }
        var local = LayoutPoint(x: 0, y: 0)
        if let point {
            let origin = window.screenFrame.origin
            local = LayoutPoint(x: point.x - origin.x - frame.origin.x, y: point.y - origin.y - frame.origin.y)
        }
        if phase == .left {
            graphHost.send(drag: .exited)
            return false
        }
        let payload = payloadOfWindowsDrop(payloadId, text)
        let event: _DragEvent = switch phase {
        case .entered, .over: .moved(payload, local)
        default: .dropped(payload, local)
        }
        return graphHost.send(drag: event)
    }
}
#endif
