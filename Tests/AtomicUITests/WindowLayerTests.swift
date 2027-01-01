#if os(macOS)
import AppKit
import AtomicGraph
import AtomicRender
import Observation
import Testing
@_spi(Host) @testable import AtomicCore
@testable import AtomicUI

/// Where the content of a window is drawn, by CoreGraphics; with Skia (ATOMIC_SKIA=1) the GPU draws there instead.
@MainActor @Suite(.enabled(if: !SkiaLayerRenderer.isEnabled)) struct WindowLayerTests {
    /// The layers inside the one of `view` that belong to no view.
    private func drawn(_ view: NSView) -> [CALayer] { (view.layer?.sublayers ?? []).filter { $0.delegate == nil && $0.zPosition < 0 } }

    @Test func theContentOfAWindowHasALayerOfItsOwn() throws {
        let stage = Stage(Color.red, width: 60, height: 40, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        let layer = try #require(drawn(stage.hosting).first)
        #expect(layer.contents != nil)
        // Also under the title bar.
        #expect(layer.frame.size == stage.window.frame.size)
        // Drawn again in the same one.
        stage.hosting.display()
        #expect(drawn(stage.hosting).count == 1)
    }

    @Test func aViewThatIsNoLongerTheContentDrawsInItsOwn() throws {
        let stage = Stage(Color.red, width: 60, height: 40, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        try #require(drawn(stage.hosting).count == 1)
        let around = NSView(frame: stage.hosting.frame)
        around.wantsLayer = true
        stage.window.contentView = around
        around.addSubview(stage.hosting)
        stage.settle()
        stage.hosting.display()
        #expect(drawn(stage.hosting).isEmpty)
    }

    @MainActor @Observable final class Model {
        var number = 0
        var isWide = false
    }

    struct Panel: View {
        let model: Model

        var body: some View {
            VStack(alignment: .leading, spacing: 6) {
                Text("Título").font(.title)
                HStack {
                    RoundedRectangle(cornerRadius: 6).fill(.blue).frame(width: model.isWide ? 60 : 30, height: 20).shadow(radius: 3)
                    Button("Aceptar") {}.buttonStyle(.bordered)
                }
                Text("Número \(model.number)").padding(4).background(.yellow)
                Image(systemName: "star.fill").foregroundStyle(.pink)
                Color.green.opacity(0.4).frame(height: 14)
            }
            .padding(8).frame(width: 200, height: 160, alignment: .topLeading)
        }
    }

    /// The pixels a layer shows.
    private func pixels(_ layer: CALayer) throws -> [UInt8] {
        let (width, height) = (Int(layer.bounds.width), Int(layer.bounds.height))
        let context = try #require(CGContext(data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: width * 4,
                                             space: CGColorSpace(name: CGColorSpace.sRGB)!, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue))
        layer.render(in: context)
        return Array(UnsafeRawBufferPointer(start: context.data, count: width * height * 4))
    }

    @Test func onlyWhatChangesIsDrawnAgain() throws {
        let model = Model()
        let stage = Stage(Panel(model: model), width: 200, height: 160, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        let layer = try #require(drawn(stage.hosting).first)
        for step in 1...6 {
            let before = try pixels(layer)
            if step % 3 == 0 { model.isWide.toggle() } else { model.number += 7 }
            stage.settle()
            stage.hosting.display()
            let part = try pixels(layer)
            let area = stage.hosting.paintedAreas.reduce(0) { $0 + $1.width * $1.height }
            #expect(area > 0 && area < 200 * 160 * 0.6)
            #expect(part != before)
            // The same as when all is drawn.
            stage.hosting.viewDidChangeBackingProperties()
            stage.hosting.display()
            let worst = zip(part, try pixels(layer)).lazy.map { abs(Int($0) - Int($1)) }.max() ?? 0
            #expect(worst <= 4, "step \(step)")
        }
        stage.hosting.display()
        #expect(stage.hosting.paintedAreas.isEmpty)
    }

    @Test func aPictureOfTheViewIsDrawnWhereItWasAsked() throws {
        let stage = Stage(Color(red: 1, green: 0, blue: 0).opacity(0.5), width: 60, height: 40, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()
        let picture = try #require(stage.hosting.bitmapImageRepForCachingDisplay(in: stage.hosting.bounds))
        // Once, and not again with the layer.
        stage.hosting.cacheDisplay(in: stage.hosting.bounds, to: picture)
        let color = try #require(picture.colorAt(x: picture.pixelsWide / 2, y: picture.pixelsHigh / 2))
        #expect(abs(color.alphaComponent - 0.5) < 0.02 && color.redComponent > 0.8 && color.greenComponent < 0.3)
    }

    @MainActor @Observable final class ZoomModel {
        var scale: Double = 1.0
    }

    struct ScaledCards: View {
        let model: ZoomModel

        var body: some View {
            ZStack {
                ForEach(0..<20, id: \.self) { index in
                    RoundedRectangle(cornerRadius: 6)
                        .fill(Color.blue)
                        .frame(width: 24, height: 16)
                        .position(x: Double(index % 5) * 35 + 30, y: Double(index / 5) * 28 + 25)
                }
            }
            .frame(width: 200, height: 160)
            .scaleEffect(model.scale)
        }
    }

    @Test func scaledGroupPromotesToLayerWithoutRepainting() throws {
        let model = ZoomModel()
        let stage = Stage(ScaledCards(model: model), width: 200, height: 160, isShown: true)
        defer { stage.window.close() }
        stage.hosting.wantsLayer = true
        stage.hosting.display()

        // First scale change promotes the unchanged transformed group to its own CALayer.
        model.scale = 1.1
        stage.settle()
        stage.hosting.display()

        // Subsequent scale changes only update the layer transform: zero repainted areas.
        for next in [1.2, 1.3, 1.4] {
            model.scale = next
            stage.settle()
            stage.hosting.display()
            #expect(stage.hosting.paintedAreas.isEmpty, "scale \(next) should not repaint window layer")
        }

        // Verify the promoted layer renders the scaled cards in the right position compared to a direct full redraw.
        let layer = try #require(drawn(stage.hosting).first)
        let promoted = try pixels(layer)
        stage.hosting.viewDidChangeBackingProperties()
        stage.hosting.display()
        let direct = try pixels(layer)
        #expect(promoted.count == direct.count && !promoted.isEmpty)
        let diffs = zip(promoted, direct).map { abs(Int($0) - Int($1)) }
        let meanDiff = Double(diffs.reduce(0, +)) / Double(diffs.count)
        let matching = diffs.filter { $0 <= 16 }.count
        let matchRatio = Double(matching) / Double(diffs.count)
        #expect(meanDiff < 6.0, "promoted layer mean pixel diff too high: \(meanDiff)")
        #expect(matchRatio > 0.90, "promoted layer match ratio too low: \(matchRatio)")
    }
}

/// A control is one thing for what is around it, with its bezel and its title.
@MainActor @Suite struct FadedControlTests {
    private func layers(_ view: some View) throws -> (opacities: [Double], controls: Int) {
        let host = GraphHost(sharedGraph: Graph())
        var outputs: ViewOutputs?
        host.onInstantiateOutputs = { h in
            let view = view.opacity(0.5).frame(width: 200, height: 60)
            outputs = h.makeRootView(view) { value, inputs in type(of: view)._makeView(view: value, inputs: inputs) }
        }
        host.instantiateIfNeeded()
        host.render(at: Time(seconds: 0)) { _ in }
        let items = withExtendedLifetime(host) { outputs?[DisplayListOutputKey.self]?.value.items ?? [] }
        let commands = try DisplayList(items: items).renderDisplayList().commands
        var opacities: [Double] = [], controls = 0
        for command in commands {
            if case let .beginLayer(opacity, _, _) = command { opacities.append(opacity) }
            if case .control = command { controls += 1 }
        }
        return (opacities, controls)
    }

    @Test func aFadedControlIsFadedAsAWhole() throws {
        let button = try layers(Button("OK") {}.buttonStyle(.bordered))
        #expect(button.opacities == [0.5] && button.controls == 1)
        let field = try layers(TextField("", text: .constant("abc")))
        #expect(field.opacities == [0.5] && field.controls == 1)
        let choice = try layers(Picker("", selection: .constant(1)) { Text("a").tag(1); Text("b").tag(2) }.pickerStyle(.segmented).labelsHidden())
        #expect(choice.opacities == [0.5] && choice.controls == 1)
        let popup = try layers(Picker("", selection: .constant(1)) { Text("a").tag(1); Text("b").tag(2) }.labelsHidden())
        #expect(popup.opacities == [0.5] && popup.controls == 1)
    }
}
#endif
