#if os(macOS)
import Testing
import AppKit
import AtomicRender
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor @Suite(.serialized) struct NativeProgressTests {
    private func bitmap(of view: some View, width: Double, height: Double) throws -> NSBitmapImageRep {
        let screen = Screen(view, width: width, height: height)
        screen.hosting.appearance = NSAppearance(named: .aqua)
        screen.hosting.viewDidChangeEffectiveAppearance()
        screen.settle()
        let bitmap = try #require(screen.hosting.bitmapImageRepForCachingDisplay(in: screen.hosting.bounds))
        screen.hosting.cacheDisplay(in: screen.hosting.bounds, to: bitmap)
        return bitmap
    }

    /// The sRGB color at a point of the cached display, or nil for nothing drawn there.
    private func color(at x: Double, y: Double, in bitmap: NSBitmapImageRep) -> (Double, Double, Double)? {
        let scale = Double(bitmap.pixelsWide) / max(1, bitmap.size.width)
        guard let c = bitmap.colorAt(x: Int(x * scale), y: Int(y * scale))?.usingColorSpace(.sRGB),
              c.alphaComponent > 0.05 else { return nil }
        return (Double(c.redComponent), Double(c.greenComponent), Double(c.blueComponent))
    }

    /// How many rows of the column at `x` show the filled bar, in points.
    private func fillRows(in bitmap: NSBitmapImageRep, x: Double, height: Double) throws -> Int {
        let scale = Double(bitmap.pixelsWide) / max(1, bitmap.size.width)
        var rows = 0
        for y in 0..<bitmap.pixelsHigh {
            guard let c = bitmap.colorAt(x: Int(x * scale), y: y)?.usingColorSpace(.sRGB),
                  c.alphaComponent > 0.5 else { continue }
            rows += 1
        }
        return Int(Double(rows) / scale)
    }

    @Test func theLinearBarHeightFollowsTheControlSize() throws {
        for (size, height) in [(ControlSize.mini, 3.0), (.small, 3.0), (.regular, 6.0), (.large, 6.0)] {
            let bitmap = try bitmap(of: ProgressView(value: 0.4).frame(width: 180).controlSize(size),
                                    width: 200, height: 40)
            let rows = try fillRows(in: bitmap, x: 30, height: height)
            #expect(abs(Double(rows) - height) <= 1, "\(size) lays \(rows) rows for a \(height) point bar")
        }
    }

    @Test func theDeterminateBarIsGrayWhenInactiveAndTintedWhenKey() throws {
        let inactive = try bitmap(
            of: ProgressView(value: 0.5).frame(width: 180).environment(\.controlActiveState, .inactive),
            width: 200, height: 40
        )
        // The middle of the bar: the filled half gray when inactive, the track lighter, and no accent blue.
        let fill = try #require(color(at: 60, y: 20, in: inactive))
        let trackPixel = inactive.colorAt(x: 170, y: 20)?.usingColorSpace(.sRGB)
        let track = try #require(trackPixel.map { ($0.redComponent, $0.greenComponent, $0.blueComponent, $0.alphaComponent) })
        #expect(abs(fill.0 - 185.0 / 255) < 0.02 && abs(fill.1 - fill.0) < 0.02, "fill is \(fill)")
        #expect(track.3 < 0.2 && track.0 < 0.1, "track is \(track)")
        #expect(fill.2 < fill.0 + 0.1)

        // In the key window, a determinate bar uses the system accent, or the view's tint.
        let keyAccent = try bitmap(
            of: ProgressView(value: 0.5).frame(width: 180).environment(\.controlActiveState, .key),
            width: 200, height: 40
        )
        let accentFill = try #require(color(at: 60, y: 20, in: keyAccent))
        #expect(accentFill.2 > accentFill.0 + 0.3 || accentFill.0 > 0.3, "accent fill is \(accentFill)")

        let keyTinted = try bitmap(
            of: ProgressView(value: 0.5).frame(width: 180).tint(.red).environment(\.controlActiveState, .key),
            width: 200, height: 40
        )
        let redFill = try #require(color(at: 60, y: 20, in: keyTinted))
        #expect(redFill.0 > 0.7 && redFill.0 > redFill.2 + 0.4, "tinted fill is \(redFill)")
    }

    @Test func theLinearIndeterminateBarSlides() {
        let hosting = NSHostingView(rootView: ProgressView().progressViewStyle(.linear).frame(width: 200))
        hosting.appearance = NSAppearance(named: .aqua)
        hosting.viewDidChangeEffectiveAppearance()
        hosting.frame = NSRect(x: 0, y: 0, width: 200, height: 40)
        hosting.layout()
        func segment() -> Double? {
            hosting.presentedItems.withPicturesOpened.compactMap { item -> Double? in
                if case let .roundedRect(cornerRadius, r, g, b, _)? = item.content, r == g, g == b,
                   r > 0.8 && r < 0.88, item.size.width > 10, item.size.width < 100 {
                    return item.frame.x
                }
                if case let .fillRect(r, g, b, _)? = item.content, r == g, g == b,
                   r > 0.8 && r < 0.88, item.size.width > 10, item.size.width < 100 {
                    return item.frame.x
                }
                if case let .path(_, r, g, b, _, _, _, _)? = item.content, r == g, g == b,
                   r > 0.8 && r < 0.88, item.size.width > 10, item.size.width < 100 {
                    return item.frame.x
                }
                return nil
            }.first
        }
        let first = segment()
        var dump = ""
        for item in hosting.presentedItems.withPicturesOpened {
            let kind = { () -> String in
                switch item.content {
                case .capsule: return "capsule"
                case .roundedRect: return "roundedRect"
                case .fillRect: return "fillRect"
                case .path: return "path"
                case .ellipse: return "ellipse"
                default: return "other"
                }
            }()
            let channels: [Double] = switch item.content {
            case let .capsule(r, g, b, _)?, let .roundedRect(_, r, g, b, _)?, let .fillRect(r, g, b, _)?,
                 let .path(_, r, g, b, _, _, _, _)?, let .ellipse(r, g, b, _)?:
                [r, g, b]
            default:
                []
            }
            dump += "\(kind) \(item.frame.x)-\(item.size.width)x\(item.size.height) \(channels) | "
        }
        #expect(first != nil, "items: \(dump)")
    }

    /// The bounding box of everything drawn, in points.
    private func bounds(of bitmap: NSBitmapImageRep) throws -> (width: Double, height: Double) {
        let scale = Double(bitmap.pixelsWide) / max(1, bitmap.size.width)
        var minX = Int.max, maxX = -1, minY = Int.max, maxY = -1
        for y in 0..<bitmap.pixelsHigh {
            for x in 0..<bitmap.pixelsWide {
                guard let c = bitmap.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.05,
                      c.redComponent < 0.97 || c.greenComponent < 0.97 else { continue }
                minX = min(minX, x); maxX = max(maxX, x); minY = min(minY, y); maxY = max(maxY, y)
            }
        }
        guard maxX >= 0 else { throw CancellationError() }
        return (Double(maxX - minX + 1) / scale, Double(maxY - minY + 1) / scale)
    }

    @Test func theIndeterminateCircularSpinnerIsAThirtyTwoPointBurst() throws {
        let bitmap = try bitmap(of: ProgressView(), width: 120, height: 80)
        let bounds = try bounds(of: bitmap)
        #expect(abs(bounds.width - 32) <= 2, "spinner is \(bounds.width) points wide")
    }

    @Test func theIndeterminateCircularIsSmallerAtSmallSize() throws {
        let bitmap = try bitmap(of: ProgressView().controlSize(.small), width: 120, height: 80)
        let bounds = try bounds(of: bitmap)
        #expect(abs(bounds.width - 16) <= 2, "small spinner is \(bounds.width) points wide")
    }

    @Test func theIndeterminatePhaseTurnsAroundThePeriod() {
        // The phase of the slide is cyclic: nine tenths of the period ahead, the segment is halfway across.
        let a = _progressPhase(Date(timeIntervalSinceReferenceDate: 900), period: 1.8)
        let b = _progressPhase(Date(timeIntervalSinceReferenceDate: 900.9), period: 1.8)
        #expect(a >= 0 && a < 1 && abs(b - a) > 0.4 && abs(b - a) < 0.6)
    }

    @Test func theDeterminateCircularRingFollowsWindowActiveState() throws {
        let inactive = try bitmap(
            of: ProgressView(value: 0.3).progressViewStyle(.circular).environment(\.controlActiveState, .inactive),
            width: 120, height: 80
        )
        // When inactive, the darkest drawn pixel is the gray arc; the accent blue never shows.
        var darkest = (1.0, 1.0, 1.0)
        for y in 0..<inactive.pixelsHigh {
            for x in 0..<inactive.pixelsWide {
                guard let c = inactive.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.05 else { continue }
                let own = (c.redComponent + c.greenComponent + c.blueComponent) / 3
                if own < (darkest.0 + darkest.1 + darkest.2) / 3 { darkest = (c.redComponent, c.greenComponent, c.blueComponent) }
            }
        }
        #expect(darkest.0 < 0.85 && darkest.2 < 0.95 && abs(darkest.0 - darkest.1) < 0.1, "darkest is \(darkest)")

        // In the key window, a tinted circular ring draws in its tint.
        let tinted = try bitmap(
            of: ProgressView(value: 0.3).progressViewStyle(.circular).tint(.red).environment(\.controlActiveState, .key),
            width: 120, height: 80
        )
        var foundRed = false
        for y in 0..<tinted.pixelsHigh {
            for x in 0..<tinted.pixelsWide {
                guard let c = tinted.colorAt(x: x, y: y)?.usingColorSpace(.sRGB), c.alphaComponent > 0.5 else { continue }
                if c.redComponent > 0.7 && c.redComponent > c.blueComponent + 0.4 { foundRed = true; break }
            }
        }
        #expect(foundRed)
    }
}
#endif
