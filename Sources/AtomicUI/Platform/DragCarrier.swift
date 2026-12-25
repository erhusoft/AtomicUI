#if os(macOS)
import AppKit
import enum AtomicGraphics.MacBitmapRenderer
import UniformTypeIdentifiers
@_spi(Host) import AtomicCore

/// Takes what is dragged from a view to other views and apps, as the source of a drag of the system.
final class _DragCarrier: NSObject, NSDraggingSource, NSPasteboardItemDataProvider {
    /// Says that the drag comes from the app, for the views that take what other apps could not read.
    static let type = NSPasteboard.PasteboardType("com.atomicui.drag")

    let payload: _DragPayload
    var onEnd: () -> Void = {}
    private let provider: NSItemProvider?

    init(_ payload: _DragPayload) {
        self.payload = payload
        provider = itemProviders(of: payload).first
    }

    /// What goes on the pasteboard of the drag. Its data is made when someone asks for it.
    func pasteboardItem() -> NSPasteboardItem {
        let item = NSPasteboardItem()
        let types = provider?.registeredTypeIdentifiers ?? []
        if !types.isEmpty { item.setDataProvider(self, forTypes: types.map { .init($0) }) }
        item.setData(Data(), forType: Self.type)
        return item
    }

    func pasteboard(_ pasteboard: NSPasteboard?, item: NSPasteboardItem, provideDataForType type: NSPasteboard.PasteboardType) {
        guard let provider, let data = _Pasteboards.data(of: type.rawValue, from: provider) else { return }
        item.setData(data, forType: type)
    }

    func draggingSession(_ session: NSDraggingSession, sourceOperationMaskFor context: NSDraggingContext) -> NSDragOperation { .every }

    func draggingSession(_ session: NSDraggingSession, endedAt screenPoint: NSPoint, operation: NSDragOperation) { onEnd() }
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
