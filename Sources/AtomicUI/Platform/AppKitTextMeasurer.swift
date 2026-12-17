#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore
import AtomicRender

/// The font text is both measured and drawn with: the named one, or the system font when it is not installed.
func platformFont(name: String, size: Double, isBold: Bool, isItalic: Bool) -> NSFont {
    let font = NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size, weight: isBold ? .bold : .regular)
    var traits = font.fontDescriptor.symbolicTraits
    if isBold { traits.insert(.bold) }
    if isItalic { traits.insert(.italic) }
    return NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: size) ?? font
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
}
#endif
