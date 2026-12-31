import Testing
import Foundation
import AtomicCore
@testable import AtomicUI
import AtomicRender
#if os(macOS)
#if canImport(AppKit)
import AppKit
#else
import AtomicKit
#endif
#endif

@Suite("AtomicUIAsyncImageTests")
@MainActor
struct AtomicUIAsyncImageTests {
    @Test
    @MainActor
    func testAsyncImageInitialization() {
        let url = URL(string: "https://example.com/photo.png")
        let imgView = AsyncImage(url: url) { phase in
            switch phase {
            case .empty:
                Text("Loading...")
            case .success(let image):
                image
            case .failure:
                Text("Error")
            }
        }
        _ = imgView
    }

    @Test
    @MainActor
    func testAsyncImageConvenienceInit() {
        let url = URL(string: "https://example.com/photo.png")
        let imgView = AsyncImage(url: url)
        _ = imgView
    }

    #if os(macOS)
    @Test
    @MainActor
    func decodedSizeAndDrawingReuseTheSameCachedImage() throws {
        let renderer = ImageRenderer(content: Color.red.frame(width: 12, height: 8))
        renderer.scale = 2
        let data = try #require(renderer.nsImage?.tiffRepresentation)

        let size = try #require(RenderImages.pixelSize(of: .encoded(data)))
        #expect(size.width == 24)
        #expect(size.height == 16)
        let first = try #require(RenderImages.image(for: data))
        let second = try #require(RenderImages.image(for: data))
        #expect(first === second)
    }
    #endif
}
