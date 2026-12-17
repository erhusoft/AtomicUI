#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// Answers for a server that does not exist, so that nothing goes to the network.
private final class FakeServer: URLProtocol {
    override class func canInit(with request: URLRequest) -> Bool {
        request.url?.host == "images.invalid"
    }

    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        let found = request.url?.lastPathComponent == "red.png"
        let response = HTTPURLResponse(url: request.url!, statusCode: found ? 200 : 404, httpVersion: nil, headerFields: nil)!
        client?.urlProtocol(self, didReceive: response, cacheStoragePolicy: .notAllowed)
        // A server may send an image along with its error.
        client?.urlProtocol(self, didLoad: redImage(width: 40, height: 20))
        client?.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() {}
}

private func redImage(width: Int, height: Int) -> Data {
    let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: width, pixelsHigh: height, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)!
    for y in 0..<height {
        for x in 0..<width {
            bitmap.setColor(NSColor(deviceRed: 1, green: 0, blue: 0, alpha: 1), atX: x, y: y)
        }
    }
    return bitmap.representation(using: .png, properties: [:])!
}

private final class Choice: ObservableObject {
    @Published var url: URL?
    init(_ url: URL?) { self.url = url }
}

private struct Picture: View {
    @ObservedObject var choice: Choice
    var scale: Double = 1

    var body: some View {
        AsyncImage(url: choice.url, scale: scale) { phase in
            switch phase {
            case .empty: Text("loading")
            case .success(let image): image
            case .failure: Text("failed")
            }
        }
    }
}

private struct Simple: View {
    let url: URL?

    var body: some View {
        VStack {
            AsyncImage(url: url) { $0.resizable().frame(width: 30, height: 30) } placeholder: { Text("waiting") }
        }
    }
}

@MainActor @Suite(.serialized) struct AsyncImageLoadingTests {
    init() {
        URLProtocol.registerClass(FakeServer.self)
    }

    private func file(width: Int, height: Int) throws -> URL {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        try redImage(width: width, height: height).write(to: url)
        return url
    }

    /// Loading ends some time later, away from the test.
    private func wait<V: View>(_ screen: Screen<V>, until condition: () -> Bool) async throws {
        for _ in 0..<300 where !condition() {
            try await Task.sleep(nanoseconds: 10_000_000)
            screen.settle()
        }
    }

    private func images<V: View>(in screen: Screen<V>) -> [CGRect] {
        screen.hosting.presentedItems.compactMap { item in
            guard case .encodedImage? = item.content else { return nil }
            return CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
        }
    }

    @Test func aFileIsShownAtItsSize() async throws {
        let screen = Screen(Picture(choice: Choice(try file(width: 40, height: 20))))
        #expect(screen.strings == ["loading"])
        try await wait(screen) { !images(in: screen).isEmpty }
        #expect(images(in: screen).map(\.size) == [CGSize(width: 40, height: 20)])
        #expect(screen.strings.isEmpty)
    }

    @Test func theScaleDividesItsSize() async throws {
        let screen = Screen(Picture(choice: Choice(try file(width: 40, height: 20)), scale: 2))
        try await wait(screen) { !images(in: screen).isEmpty }
        #expect(images(in: screen).map(\.size) == [CGSize(width: 20, height: 10)])
    }

    @Test func theImageIsDrawnOnTheScreen() async throws {
        let screen = Screen(Picture(choice: Choice(try file(width: 40, height: 20))))
        try await wait(screen) { !images(in: screen).isEmpty }
        let frame = try #require(images(in: screen).first)
        let bitmap = try #require(screen.hosting.bitmapImageRepForCachingDisplay(in: screen.hosting.bounds))
        screen.hosting.cacheDisplay(in: screen.hosting.bounds, to: bitmap)
        let scale = Double(bitmap.pixelsWide) / screen.hosting.bounds.width
        let color = try #require(bitmap.colorAt(x: Int(frame.midX * scale), y: Int(frame.midY * scale))?
            .usingColorSpace(.sRGB))
        #expect(color.redComponent > 0.8 && color.greenComponent < 0.3 && color.blueComponent < 0.3)
    }

    @Test func whatIsNotAnImageFails() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).png")
        try Data("not an image".utf8).write(to: url)
        let screen = Screen(Picture(choice: Choice(url)))
        try await wait(screen) { screen.strings == ["failed"] }
        #expect(screen.strings == ["failed"])
    }

    @Test func aMissingFileFails() async throws {
        let screen = Screen(Picture(choice: Choice(URL(fileURLWithPath: "/no/such/image.png"))))
        try await wait(screen) { screen.strings == ["failed"] }
        #expect(screen.strings == ["failed"])
    }

    @Test func aServerIsAsked() async throws {
        let screen = Screen(Picture(choice: Choice(URL(string: "https://images.invalid/red.png"))))
        try await wait(screen) { !images(in: screen).isEmpty }
        #expect(images(in: screen).map(\.size) == [CGSize(width: 40, height: 20)])
    }

    @Test func anErrorOfTheServerFails() async throws {
        let screen = Screen(Picture(choice: Choice(URL(string: "https://images.invalid/gone.png"))))
        try await wait(screen) { screen.strings == ["failed"] }
        #expect(screen.strings == ["failed"])
    }

    @Test func anotherAddressLoadsAgain() async throws {
        let choice = Choice(try file(width: 40, height: 20))
        let screen = Screen(Picture(choice: choice))
        try await wait(screen) { !images(in: screen).isEmpty }
        choice.url = try file(width: 30, height: 30)
        try await wait(screen) { images(in: screen).first?.width == 30 }
        #expect(images(in: screen).map(\.size) == [CGSize(width: 30, height: 30)])
        choice.url = nil
        try await wait(screen) { screen.strings == ["loading"] }
        #expect(screen.strings == ["loading"] && images(in: screen).isEmpty)
    }

    @Test func aPlaceholderStandsInUntilTheImageArrives() async throws {
        let screen = Screen(Simple(url: try file(width: 40, height: 20)))
        #expect(screen.strings == ["waiting"])
        try await wait(screen) { !images(in: screen).isEmpty }
        #expect(images(in: screen).map(\.size) == [CGSize(width: 30, height: 30)])
    }
}
#endif
