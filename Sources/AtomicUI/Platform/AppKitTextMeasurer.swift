#if canImport(Darwin)
import AppKit
@_spi(Host) import AtomicCore

/// The font text is both measured and drawn with: the named one, or the system font when it is not installed.
func platformFont(name: String, size: Double, isBold: Bool, isItalic: Bool) -> NSFont {
    let font = NSFont(name: name, size: size) ?? NSFont.systemFont(ofSize: size, weight: isBold ? .bold : .regular)
    var traits = font.fontDescriptor.symbolicTraits
    if isBold { traits.insert(.bold) }
    if isItalic { traits.insert(.italic) }
    return NSFont(descriptor: font.fontDescriptor.withSymbolicTraits(traits), size: size) ?? font
}

/// Measures text the way AppKit draws it.
struct AppKitTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        let style = text.measuredStyle
        let font = platformFont(name: style.fontName, size: style.size, isBold: style.isBold, isItalic: style.isItalic)
        var available = Double.greatestFiniteMagnitude
        if let width = proposal.width, width.isFinite {
            available = max(1, width)
        }
        let bounds = (text.rawString as NSString).boundingRect(
            with: NSSize(width: available, height: .greatestFiniteMagnitude),
            options: [.usesLineFragmentOrigin, .usesFontLeading],
            attributes: [.font: font])
        return LayoutSize(width: bounds.width.rounded(.up), height: bounds.height.rounded(.up))
    }
}
#endif
