@_spi(Host) import AtomicCore
import AtomicKit

extension Text.LineStyle {
    /// The style an AppKit underline style draws, or `nil` when it draws none
    /// (`SwiftUI.Text.LineStyle.init(nsUnderlineStyle:)`).
    public init?(nsUnderlineStyle: NSUnderlineStyle) {
        guard nsUnderlineStyle.rawValue & 0xF != 0 else { return nil }
        let pattern: Pattern = switch nsUnderlineStyle.rawValue & 0x700 {
        case 0x100: .dot
        case 0x200: .dash
        case 0x300: .dashDot
        case 0x400: .dashDotDot
        default: .solid
        }
        self.init(pattern: pattern)
    }
}
