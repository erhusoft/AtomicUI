#if os(macOS)
import AtomicKit
@_spi(Host) import AtomicCore
import AtomicRender

/// The font text is both measured and drawn with: the named one, or the system font when it is not installed.
func platformFont(name: String, size: Double, isBold: Bool, isItalic: Bool) -> NSFont {
    NSFont(name: name, size: size, weight: isBold ? .bold : .regular, isBold: isBold, isItalic: isItalic)
}

/// Measures text the way AtomicRender draws it: the same font, attributes, lines and ellipsis.
struct AppKitTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        var width: Double?
        if let proposed = proposal.width, proposed.isFinite {
            width = max(1, proposed)
        }
        let size = NativeMacRenderer.size(of: text.renderText, width: width)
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

    func baselines(of text: Text, width: Double) -> (first: Double, last: Double)? {
        NativeMacRenderer.baselines(of: text.renderText, width: max(1, width))
    }
}
#endif
