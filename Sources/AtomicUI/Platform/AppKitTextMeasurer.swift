#if os(macOS)
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicRender

/// The font text is both measured and drawn with: the named one, or the system font when it is not installed.
func platformFont(name: String, size: Double, isBold: Bool, isItalic: Bool) -> AtomicKit.NSFont {
    NSFont(name: name, size: size, weight: isBold ? .bold : .regular, isBold: isBold, isItalic: isItalic)
}

/// Measures text the way AtomicRender draws it: the same font, attributes, lines and ellipsis.
struct AppKitTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.finite
        let size = RenderTextMeasures.of(text.renderText).measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
    }

    func spacing(of text: Text) -> TextSpacing? {
        let text = text.renderText
        guard !text.string.isEmpty else { return TextSpacing(above: 0, below: 0) }
        let spacing = NativeMacRenderer.spacing(of: text)
        return TextSpacing(above: spacing.above, below: spacing.below, leading: spacing.leading)
    }

    func capHeight(of font: Font?) -> Double? {
        NativeMacRenderer.capHeight(of: Text(verbatim: "").font(font).renderText)
    }

    func fieldLineHeight(of font: Font?, isIdeal: Bool) -> Double? {
        NativeMacRenderer.fieldLineHeight(of: Text(verbatim: "").font(font).renderText, isIdeal: isIdeal)
    }

    func baselines(of text: Text, width: Double) -> (first: Double, last: Double)? {
        NativeMacRenderer.baselines(of: text.renderText, width: max(1, width))
    }

    func prepared(_ text: Text) -> (any PreparedText)? { AppKitPreparedText(text.renderText) }

    func lines(of text: RenderText, in size: LayoutSize) -> RenderTextLines {
        .of(text, width: Double(size.width), height: Double(size.height))
    }
}

private final class AppKitPreparedText: PreparedText {
    private let measures: RenderTextMeasures
    let spacing: TextSpacing?

    init(_ text: RenderText) {
        measures = .of(text)
        if text.string.isEmpty {
            spacing = TextSpacing(above: 0, below: 0)
        } else {
            let given = measures.spacing
            spacing = TextSpacing(above: given.above, below: given.below, leading: given.leading)
        }
    }

    func size(proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.finite
        let size = measures.measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
    }

    func baselines(in size: LayoutSize) -> (first: Double, last: Double)? {
        measures.measure(width: max(0, size.width), height: size.height).baselines
    }
}

private extension ProposedLayoutSize {
    /// What limits a text: nothing does where there is no end of room.
    var finite: (width: Double?, height: Double?) {
        (width.flatMap { $0.isFinite ? max(0, Double($0)) : nil }, height.flatMap { $0.isFinite ? max(0, Double($0)) : nil })
    }
}
#endif
