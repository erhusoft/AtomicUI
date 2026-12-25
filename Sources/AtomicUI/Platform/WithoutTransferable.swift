// What the apps use of CoreTransferable, UniformTypeIdentifiers and AppKit, for the systems without them.
#if !canImport(Darwin)
import AtomicGraphics
import AtomicKit
@_spi(Host) import AtomicRender
@_spi(Host) import AtomicCore
import Foundation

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

/// There is no panel to choose files yet: whoever asks for one is told that it cannot be done.
private struct _NoFilePanel: _RemoveGlobalActorIsolation, ViewModifier {
    @Binding var isPresented: Bool
    let fail: (any Error) -> Void

    func body(content: Content) -> some View {
        content.onChange(of: isPresented, initial: true) { _, presented in
            guard presented else { return }
            isPresented = false
            fail(CocoaError(.featureUnsupported))
        }
    }
}

nonisolated extension View {
    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType],
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        modifier(_NoFilePanel(isPresented: isPresented) { onCompletion(.failure($0)) })
    }

    public func fileImporter(
        isPresented: Binding<Bool>, allowedContentTypes: [UTType], allowsMultipleSelection: Bool,
        onCompletion: @escaping (_ result: Result<[URL], any Error>) -> Void
    ) -> some View {
        modifier(_NoFilePanel(isPresented: isPresented) { onCompletion(.failure($0)) })
    }

    public func fileExporter<D: FileDocument>(
        isPresented: Binding<Bool>, document: D?, contentType: UTType, defaultFilename: String? = nil,
        onCompletion: @escaping (_ result: Result<URL, any Error>) -> Void
    ) -> some View {
        modifier(_NoFilePanel(isPresented: isPresented) { onCompletion(.failure($0)) })
    }

    /// Nothing tells the app yet to open a URL.
    public func onOpenURL(perform action: @escaping (URL) -> Void) -> some View { self }
}

/// A button to share something, which cannot be used while there is no menu to do it (`SwiftUI.ShareLink`).
public struct ShareLink<Item: Transferable, Label: View>: _RemoveGlobalActorIsolation, View {
    let label: Label

    public init(item: Item, subject: Text? = nil, message: Text? = nil, @ViewBuilder label: () -> Label) {
        self.label = label()
    }

    public var body: some View { Button {} label: { label }.disabled(true) }
}

extension ShareLink where Label == AtomicUI.Label<Text, Image> {
    public init(item: Item, subject: Text? = nil, message: Text? = nil) {
        self.init("Share…", item: item, subject: subject, message: message)
    }

    public init(_ titleKey: LocalizedStringKey, item: Item, subject: Text? = nil, message: Text? = nil) {
        label = AtomicUI.Label(titleKey, systemImage: "square.and.arrow.up")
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
    /// The image of AtomicKit, at its size (`SwiftUI.Image.init(nsImage:)`).
    public init(nsImage: AtomicKit.NSImage) {
        self.init(_loaded: _ImageData(RenderBitmap(native: nsImage), width: nsImage.size.width, height: nsImage.size.height))
    }
}
#endif
