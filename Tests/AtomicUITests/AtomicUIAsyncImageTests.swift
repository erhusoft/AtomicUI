import Testing
import Foundation
import AtomicCore
import AtomicUI

@Suite("AtomicUIAsyncImageTests")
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
}
