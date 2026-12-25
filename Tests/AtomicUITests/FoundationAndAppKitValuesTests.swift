#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

/// The expected values are what SwiftUI gives on the Mac [O: small program].
@MainActor struct FoundationAndAppKitValuesTests {
    private func kept<T: Codable & Equatable>(_ value: T) throws -> String {
        let encoder = JSONEncoder()
        encoder.outputFormatting = .sortedKeys
        let data = try encoder.encode(value)
        #expect(try JSONDecoder().decode(T.self, from: data) == value)
        return String(decoding: data, as: UTF8.self)
    }

    @Test func theColumnsShownAreKeptAsSwiftUIDoes() throws {
        #expect(try kept(NavigationSplitViewVisibility.automatic) == #"{"isAutomatic":true,"kind":1}"#)
        #expect(try kept(NavigationSplitViewVisibility.all) == #"{"isAutomatic":false,"kind":2}"#)
        #expect(try kept(NavigationSplitViewVisibility.doubleColumn) == #"{"isAutomatic":false,"kind":1}"#)
        #expect(try kept(NavigationSplitViewVisibility.detailOnly) == #"{"isAutomatic":false,"kind":0}"#)
        #expect(try kept(Color.Resolved(red: 0, green: 0, blue: 0)) == "[0,0,0,1]")
    }

    @Test func aPointGoesThroughAProjection() {
        let point = CGPoint(x: 3, y: 4)
        #expect(point.applying(ProjectionTransform(CoreGraphics.CGAffineTransform(a: 2, b: 0, c: 0, d: 3, tx: 1, ty: 1))) == CGPoint(x: 7, y: 13))
        var projection = ProjectionTransform()
        projection.m13 = 0.1
        #expect(abs(point.applying(projection).x - 2.3076923) < 1e-6)
    }

    private struct Payload: Codable, Equatable { var a = 1, s = "x" }

    @Test func anActivityCarriesATypedPayload() throws {
        let activity = NSUserActivity(activityType: "t")
        activity.userInfo = ["k": 3]
        try activity.setTypedPayload(Payload())
        #expect(activity.userInfo?.count == 2 && activity.userInfo?["a"] as? Int == 1)
        #expect(try activity.typedPayload(Payload.self) == Payload())
        #expect(throws: DecodingError.self) { try NSUserActivity(activityType: "t").typedPayload(Payload.self) }
    }

    @Test func aColorBecomesOneOfAppKit() throws {
        let plain = NSColor(Color(red: 0.2, green: 0.4, blue: 0.6, opacity: 0.5))
        #expect(abs(plain.greenComponent - 0.4) < 1e-4 && plain.alphaComponent == 0.5)
        let label = NSColor(Color.primary)
        func white(_ name: NSAppearance.Name) -> CGFloat {
            var white: CGFloat = 0
            NSAppearance(named: name)?.performAsCurrentDrawingAppearance { white = label.usingColorSpace(.sRGB)!.redComponent }
            return white
        }
        #expect(white(.aqua) < 0.1 && white(.darkAqua) > 0.9)
    }

    private final class Told { var lines: [String] = [] }

    @Test func aHostedViewChangesWithTheAnimationOfItsUpdate() async throws {
        struct Plain: NSViewRepresentable {
            func makeNSView(context: Context) -> NSView { NSView() }
            func updateNSView(_ nsView: NSView, context: Context) {}
        }
        let told = Told()
        func run(_ animation: Animation?) {
            NSViewRepresentableContext<Plain>(transaction: Transaction(animation: animation)).animate {
                told.lines.append("implicit \(NSAnimationContext.current.allowsImplicitAnimation)")
            } completion: { told.lines.append("done") }
            told.lines.append("after")
        }
        run(nil)
        #expect(told.lines == ["implicit false", "done", "after"])
        told.lines = []
        run(.default)
        for _ in 0..<100 where told.lines.count < 3 { try await Task.sleep(for: .milliseconds(20)) }
        #expect(told.lines == ["implicit true", "after", "done"])
    }
}
#endif
