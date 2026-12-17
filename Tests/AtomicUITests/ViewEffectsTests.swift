#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private let red = Color(red: 1, green: 0, blue: 0)

private final class Log: @unchecked Sendable {
    var events: [String] = []
}

/// A red bar of 60 by 20 in the middle of a window of 200 by 200.
private struct Bar<Effect: ViewModifier>: View {
    let effect: Effect

    var body: some View {
        red.frame(width: 60, height: 20).modifier(effect)
    }
}

private struct Opacity: ViewModifier {
    let value: Double
    func body(content: Content) -> some View { content.opacity(value) }
}

private struct Turned: ViewModifier {
    let degrees: Double
    var anchor = UnitPoint.center
    func body(content: Content) -> some View { content.rotationEffect(.degrees(degrees), anchor: anchor) }
}

private struct Scaled: ViewModifier {
    let x: Double
    let y: Double
    func body(content: Content) -> some View { content.scaleEffect(CGSize(width: x, height: y)) }
}

private struct Slid: GeometryEffect {
    func effectValue(size: CGSize) -> ProjectionTransform {
        ProjectionTransform(CGAffineTransform(translationX: size.width, y: 0))
    }
}

private struct Buttons: View {
    let log: Log

    var body: some View {
        VStack(spacing: 60) {
            Button("big") { log.events.append("big") }
                .scaleEffect(3)
            Button("gone") { log.events.append("gone") }
                .opacity(0)
            Button("turned") { log.events.append("turned") }
                .rotationEffect(.degrees(90))
        }
    }
}

private struct Changing: View {
    @State private var on = false

    var body: some View {
        VStack(spacing: 20) {
            Button("change") { withAnimation(.linear(duration: 1)) { on = true } }
            red.frame(width: 60, height: 20)
                .rotationEffect(.degrees(on ? 90 : 0))
                .opacity(on ? 0.2 : 1)
        }
    }
}

@MainActor @Suite(.serialized) struct ViewEffectsTests {
    private func screen<V: View>(_ view: V) -> Screen<V> {
        Screen(view, width: 200, height: 200)
    }

    /// How red the window is at a point: 1 for the bar as it is, 0 where there is none of it.
    private func redness<V: View>(_ x: Double, _ y: Double, in screen: Screen<V>) throws -> Double {
        let bitmap = try #require(screen.hosting.bitmapImageRepForCachingDisplay(in: screen.hosting.bounds))
        screen.hosting.cacheDisplay(in: screen.hosting.bounds, to: bitmap)
        let scale = Double(bitmap.pixelsWide) / screen.hosting.bounds.width
        guard let color = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB),
              color.redComponent > 0.5, color.greenComponent < 0.5 else { return 0 }
        return color.alphaComponent
    }

    @Test func opacityLetsWhatIsBehindShow() throws {
        #expect(try redness(100, 100, in: screen(Bar(effect: Opacity(value: 1)))) > 0.9)
        let half = try redness(100, 100, in: screen(Bar(effect: Opacity(value: 0.5))))
        #expect(half > 0.2 && half < 0.8)
        #expect(try redness(100, 100, in: screen(Bar(effect: Opacity(value: 0)))) == 0)
    }

    @Test func rotationTurnsAroundTheCentre() throws {
        let screen = screen(Bar(effect: Turned(degrees: 90)))
        #expect(try redness(100, 75, in: screen) > 0.9)
        #expect(try redness(100, 125, in: screen) > 0.9)
        #expect(try redness(75, 100, in: screen) == 0)
    }

    @Test func rotationIsClockwiseAboutItsAnchor() throws {
        // About its leading end, the bar swings down from there.
        let screen = screen(Bar(effect: Turned(degrees: 90, anchor: .leading)))
        #expect(try redness(70, 140, in: screen) > 0.9)
        #expect(try redness(70, 60, in: screen) == 0)
    }

    @Test func scaleGrowsAndShrinksEachWay() throws {
        let screen = screen(Bar(effect: Scaled(x: 2, y: 0.5)))
        #expect(try redness(45, 100, in: screen) > 0.9)
        #expect(try redness(155, 100, in: screen) > 0.9)
        #expect(try redness(100, 92, in: screen) == 0)
    }

    @Test func aGeometryEffectOfItsOwnMovesTheView() throws {
        let screen = screen(Bar(effect: Slid()))
        #expect(try redness(150, 100, in: screen) > 0.9)
        #expect(try redness(80, 100, in: screen) == 0)
    }

    @Test func pressesFollowWhatIsSeen() throws {
        let log = Log()
        let screen = Screen(Buttons(log: log), width: 240, height: 300)
        func centre(_ title: String) throws -> CGPoint {
            let region = try #require(screen.texts.first { $0.string == title })
            let width = (title as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: 13)]).width
            return CGPoint(x: region.x + width / 2, y: region.y + 8)
        }
        let big = try centre("big")
        // Well outside the button as it is laid out, inside it as it is drawn.
        screen.click(x: big.x + 35, y: big.y)
        #expect(log.events == ["big"])
        let gone = try centre("gone")
        screen.click(x: gone.x, y: gone.y)
        #expect(log.events == ["big"])
        let turned = try centre("turned")
        // Above where the button is laid out, inside it once it stands on end.
        screen.click(x: turned.x, y: turned.y - 24)
        #expect(log.events == ["big", "turned"])
    }

    @Test func theyGlideInsideWithAnimation() throws {
        let screen = screen(Changing())
        final class Clock { var now = 10.0 }
        let clock = Clock()
        screen.hosting.animationClock = { clock.now }
        screen.settle()
        try screen.click("change")
        func state() -> (opacity: Double, angle: Double) {
            var opacity = 1.0, angle = 0.0
            for item in screen.hosting.presentedItems {
                if case .beginOpacity(let value)? = item.content { opacity = value }
                if case .beginTransform(let transform)? = item.content { angle = transform.angle * 180 / .pi }
            }
            return (opacity, angle)
        }
        clock.now += 0.5
        screen.settle()
        #expect(abs(state().opacity - 0.6) < 0.05 && abs(state().angle - 45) < 3)
        clock.now += 1
        screen.settle()
        #expect(abs(state().opacity - 0.2) < 0.001 && abs(state().angle - 90) < 0.001)
    }
}
#endif
