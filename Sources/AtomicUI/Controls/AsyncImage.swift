import Foundation
import AtomicCore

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
public struct AsyncImage<Content: View>: View {
    public typealias Body = Content

    public let url: URL?
    public let scale: Double
    private let content: (AsyncImagePhase) -> Content

    public init(
        url: URL?,
        scale: Double = 1,
        @ViewBuilder content: @escaping (AsyncImagePhase) -> Content
    ) {
        self.url = url
        self.scale = scale
        self.content = content
    }

    public var body: Content {
        if let url = url {
            return content(.success(Image(url.lastPathComponent)))
        } else {
            return content(.empty)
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
