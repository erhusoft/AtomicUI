#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

/// The keyboard side of a hosting view. Keys go through the text input system, so that dead keys and input methods
/// compose characters before they arrive. Objective-C members cannot be declared by a generic class, hence this one.
open class _KeyboardInputView: NSView, @preconcurrency NSTextInputClient {
    /// The characters being composed, which are not shown yet.
    private var markedText = ""

    func deliver(_ input: TextInputEvent) {}

    open override var acceptsFirstResponder: Bool { true }

    open override func keyDown(with event: NSEvent) {
        interpretKeyEvents([event])
    }

    open override func doCommand(by selector: Selector) {
        switch selector {
        case #selector(NSResponder.deleteBackward(_:)): deliver(.deleteBackward)
        case #selector(NSResponder.insertNewline(_:)): deliver(.submit)
        case #selector(NSResponder.insertTab(_:)): deliver(.focusNext)
        case #selector(NSResponder.insertBacktab(_:)): deliver(.focusPrevious)
        default: break
        }
    }

    public func insertText(_ string: Any, replacementRange: NSRange) {
        markedText = ""
        let typed = (string as? NSAttributedString)?.string ?? (string as? String) ?? ""
        if !typed.isEmpty {
            deliver(.insert(typed))
        }
    }

    public func setMarkedText(_ string: Any, selectedRange: NSRange, replacementRange: NSRange) {
        markedText = (string as? NSAttributedString)?.string ?? (string as? String) ?? ""
    }

    public func unmarkText() {
        markedText = ""
    }

    public func hasMarkedText() -> Bool {
        !markedText.isEmpty
    }

    public func markedRange() -> NSRange {
        hasMarkedText()
            ? NSRange(location: 0, length: markedText.utf16.count)
            : NSRange(location: NSNotFound, length: 0)
    }

    public func selectedRange() -> NSRange {
        NSRange(location: NSNotFound, length: 0)
    }

    public func attributedSubstring(forProposedRange range: NSRange, actualRange: NSRangePointer?) -> NSAttributedString? {
        nil
    }

    public func validAttributesForMarkedText() -> [NSAttributedString.Key] {
        []
    }

    /// Where input methods show their candidates: the bottom of the view, for now.
    public func firstRect(forCharacterRange range: NSRange, actualRange: NSRangePointer?) -> NSRect {
        window?.convertToScreen(convert(NSRect(x: 0, y: bounds.maxY, width: 0, height: 0), to: nil)) ?? .zero
    }

    public func characterIndex(for point: NSPoint) -> Int {
        NSNotFound
    }
}
#elseif os(Windows)
import AtomicKit

/// Legacy Windows view. Native keyboard integration and the AtomicRender backend remain pending.
public typealias _KeyboardInputView = NSView
#endif
