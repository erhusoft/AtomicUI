import Foundation
import AtomicCore
#if os(Windows)
import AtomicRender
#endif
#if canImport(FoundationNetworking)
import FoundationNetworking
#endif

/// The current phase of an asynchronous image load (`SwiftUI.AsyncImagePhase`).
public enum AsyncImagePhase {
    /// No image is loaded.
    case empty
    /// An image successfully loaded.
    case success(Image)
    /// An image failed to load with an error.
    case failure(any Error)

    /// The loaded image, if any.
    public var image: Image? {
        switch self {
        case .success(let image):
            return image
        default:
            return nil
        }
    }

    /// The error that occurred when attempting to load an image, if any.
    public var error: (any Error)? {
        switch self {
        case .failure(let error):
            return error
        default:
            return nil
        }
    }
}

/// A view that asynchronously loads and displays an image (`SwiftUI.AsyncImage`).
public struct AsyncImage<Content: View>: _RemoveGlobalActorIsolation, View {
    public let url: URL?
    public let scale: Double
    private let transaction: Transaction
    private let content: (AsyncImagePhase) -> Content
    /// What arrived, and the address it came from.
    @State private var loaded: (url: URL, phase: AsyncImagePhase)?

    public init(
        url: URL?,
        scale: Double = 1,
        transaction: Transaction = Transaction(),
        @ViewBuilder content: @escaping (AsyncImagePhase) -> Content
    ) {
        self.url = url
        self.scale = scale
        self.transaction = transaction
        self.content = content
    }

    public var body: some View {
        // What came from another address is not shown while the new one loads.
        let phase = loaded.flatMap { $0.url == url ? $0.phase : nil } ?? .empty
        return content(phase).task(id: url) { await load() }
    }

    nonisolated(nonsending) private func load() async {
        loaded = nil
        guard let url else { return }
        do {
            let image = try await _ImageLoader.image(from: url, scale: scale)
            // A task that has been replaced has nothing to say.
            if !Task.isCancelled { withTransaction(transaction) { loaded = (url, .success(image)) } }
        } catch {
            if !Task.isCancelled { withTransaction(transaction) { loaded = (url, .failure(error)) } }
        }
    }
}

extension AsyncImage where Content == _ConditionalContent<Image, EmptyView> {
    public init(url: URL?, scale: Double = 1) {
        self.init(url: url, scale: scale) { phase in
            if let image = phase.image {
                image
            } else {
                EmptyView()
            }
        }
    }
}

extension AsyncImage {
    /// Shows `placeholder` until the image has arrived, and also if it never does.
    public init<I: View, P: View>(
        url: URL?,
        scale: Double = 1,
        @ViewBuilder content: @escaping (Image) -> I,
        @ViewBuilder placeholder: @escaping () -> P
    ) where Content == _ConditionalContent<I, P> {
        self.init(url: url, scale: scale) { phase in
            if let image = phase.image {
                content(image)
            } else {
                placeholder()
            }
        }
    }
}

private enum _ImageLoader {
    static func image(from url: URL, scale: Double) async throws -> Image {
        let (data, response) = try await URLSession.shared.data(from: url)
        if let status = (response as? HTTPURLResponse)?.statusCode, !(200..<300).contains(status) {
            throw URLError(.badServerResponse)
        }
#if os(macOS)
        guard let size = DecodedImages.pixelSize(for: data) else {
            throw URLError(.cannotDecodeContentData)
        }
        let scale = scale > 0 ? scale : 1
        return Image(_loaded: _ImageData(data, width: Double(size.width) / scale, height: Double(size.height) / scale))
#elseif os(Windows)
        guard let size = WindowsRenderer.pixelSize(of: .encoded(data)) else {
            throw URLError(.cannotDecodeContentData)
        }
        let scale = scale > 0 ? scale : 1
        return Image(_loaded: _ImageData(data, width: Double(size.width) / scale, height: Double(size.height) / scale))
#else
        // Images made of bytes are not drawn on this platform yet.
        throw URLError(.cannotDecodeContentData)
#endif
    }
}
