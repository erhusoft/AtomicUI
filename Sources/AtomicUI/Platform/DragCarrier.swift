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
