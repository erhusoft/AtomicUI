#if os(macOS)
import AppKit
import class AtomicKit.NSPasteboard
@_spi(Host) import AtomicCore

/// Gives the text of one help tag to AppKit when it shows the tooltip.
final class HelpTagOwner: NSObject, NSViewToolTipOwner {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    func view(_ view: NSView, stringForToolTip tag: NSView.ToolTipTag, point: NSPoint,
              userData data: UnsafeMutableRawPointer?) -> String {
        text
    }
}

extension _KeyInput {
    /// What a view hears when the Edit menu, or its shortcut, asks for a command.
    static func command(_ key: Character) -> _KeyInput {
        _KeyInput(key: key, characters: String(key), modifiers: .command, phase: .down)
    }
}

/// The keyboard side of a hosting view. Keys go through the text input system, so that dead keys and input methods
/// compose characters before they arrive. Objective-C members cannot be declared by a generic class, hence this one.
open class _KeyboardInputView: NSView, @preconcurrency NSTextInputClient, NSMenuItemValidation,
    @preconcurrency NSServicesMenuRequestor {
    /// The characters being composed, which are not shown yet.
    private var markedText = ""

    func deliver(_ input: TextInputEvent) {}

    open override var acceptsFirstResponder: Bool { true }

    open override func keyDown(with event: NSEvent) {
        // The views around the one with the keyboard hear the key first, unless an input method is composing.
        if !hasMarkedText(), let input = keyInput(event, event.isARepeat ? .repeat : .down), sendKey(input) { return }
        interpretKeyEvents([event])
    }

    open override func keyUp(with event: NSEvent) {
        if let input = keyInput(event, .up), sendKey(input) { return }
        super.keyUp(with: event)
    }

    /// Lets the views hear a key, and returns whether one took it.
    func sendKey(_ input: _KeyInput) -> Bool { false }

    /// What a view does when the app sends it `selector`.
    func commandAction(for selector: Selector) -> (() -> Void)? { nil }

    /// The selectors some view has an action for, which every hosting view then has a method for.
    private static var commands: Set<Selector> = []

    /// Makes the class answer to `selector`, so that menus find it in the responder chain.
    static func addCommand(_ selector: Selector) {
        guard !commands.contains(selector), !instancesRespond(to: selector) else { return }
        commands.insert(selector)
        let perform: @convention(block) (_KeyboardInputView, Any?) -> Void = { view, _ in
            MainActor.assumeIsolated { view.commandAction(for: selector)?() }
        }
        class_addMethod(_KeyboardInputView.self, selector, imp_implementationWithBlock(perform), "v@:@")
    }

    open override func responds(to selector: Selector!) -> Bool {
        if let selector, Self.commands.contains(selector) { return MainActor.assumeIsolated { commandAction(for: selector) != nil } }
        return super.responds(to: selector)
    }

    // MARK: Services

    /// What the views with the keyboard give to the services of other apps, and take from them.
    var services: _Services { _Services() }

    open override func validRequestor(forSendType sendType: AppKit.NSPasteboard.PasteboardType?,
                                      returnType: AppKit.NSPasteboard.PasteboardType?) -> Any? {
        let services = services
        func isText(_ type: AppKit.NSPasteboard.PasteboardType) -> Bool { _Services.matches(type, [.utf8PlainText]) }
        let sends = sendType.map { services.export(for: $0) != nil || isText($0) && selectedText() != nil } ?? true
        let takes = returnType.map { services.canTake($0) || isText($0) && canEditText } ?? true
        if sends, takes, sendType != nil || returnType != nil { return self }
        return super.validRequestor(forSendType: sendType, returnType: returnType)
    }

    public func writeSelection(to pboard: AppKit.NSPasteboard, types: [AppKit.NSPasteboard.PasteboardType]) -> Bool {
        if let selected = selectedText() {
            pboard.clearContents()
            return pboard.setString(selected, forType: .string)
        }
        let services = services
        guard let export = types.lazy.compactMap({ services.export(for: $0) }).first else { return false }
        return _Pasteboards.write(export.make(), to: pboard)
    }

    public func readSelection(from pboard: AppKit.NSPasteboard) -> Bool {
        if canEditText, let string = pboard.string(forType: .string) {
            deliver(.paste(string))
            return true
        }
        return services.take(pboard)
    }

    /// Offers a drag from another app to the views, and returns whether one takes it.
    func sendDrag(_ event: _DragEvent) -> Bool { false }

    /// What the drag in progress carries, read once for each drag.
    private var dragFromOutside: (sequence: Int, payload: _DragPayload)?

    private func dragEvent(_ sender: NSDraggingInfo, dropped: Bool) -> _DragEvent {
        if let source = sender.draggingSource as? _DragCarrier {
            // It never left the app: what it carries arrives as it is.
            dragFromOutside = (sender.draggingSequenceNumber, source.payload)
        } else if dragFromOutside?.sequence != sender.draggingSequenceNumber {
            dragFromOutside = (
                sender.draggingSequenceNumber,
                dragPayload(from: AtomicKit.NSPasteboard.fromNative(sender.draggingPasteboard))
            )
        }
        let point = convert(sender.draggingLocation, from: nil)
        let location = LayoutPoint(x: point.x, y: point.y)
        let payload = dragFromOutside?.payload ?? _DragPayload(items: [])
        return dropped ? .dropped(payload, location) : .moved(payload, location)
    }

    /// What is done with a drag here: a copy, unless the one who drags allows only something else.
    private func operation(for sender: NSDraggingInfo) -> NSDragOperation {
        guard sendDrag(dragEvent(sender, dropped: false)) else { return [] }
        let allowed = sender.draggingSourceOperationMask
        return !allowed.contains(.copy) && allowed.contains(.move) ? .move : .copy
    }

    open override func draggingEntered(_ sender: NSDraggingInfo) -> NSDragOperation {
        operation(for: sender)
    }

    open override func draggingUpdated(_ sender: NSDraggingInfo) -> NSDragOperation {
        operation(for: sender)
    }

    open override func draggingExited(_ sender: NSDraggingInfo?) {
        _ = sendDrag(.exited)
    }

    open override func performDragOperation(_ sender: NSDraggingInfo) -> Bool {
        defer { dragFromOutside = nil }
        return sendDrag(dragEvent(sender, dropped: true))
    }

    private func keyInput(_ event: NSEvent, _ phase: _KeyInput.Phase) -> _KeyInput? {
        guard let key = event.charactersIgnoringModifiers?.lowercased().first else { return nil }
        return _KeyInput(key: key, characters: event.characters ?? "", modifiers: modifiers(of: event), phase: phase)
    }

    func modifiers(of event: NSEvent) -> EventModifiers {
        let flags = event.modifierFlags
        var modifiers: EventModifiers = []
        if flags.contains(.command) { modifiers.insert(.command) }
        if flags.contains(.shift) { modifiers.insert(.shift) }
        if flags.contains(.option) { modifiers.insert(.option) }
        if flags.contains(.control) { modifiers.insert(.control) }
        return modifiers
    }

    /// Where cut and copy leave text, and paste takes it from.
    var pasteboard: AppKit.NSPasteboard = AppKit.NSPasteboard.general

    /// Presses what has this shortcut, and returns whether there was something.
    func perform(_ shortcut: _KeyShortcut) -> Bool { false }

    /// The characters selected where the keyboard is.
    func selectedText() -> String? { nil }

    open override func doCommand(by selector: Selector) {
        let movements: [(Selector, Selector, TextMovement)] = [
            (#selector(NSResponder.moveLeft(_:)), #selector(NSResponder.moveLeftAndModifySelection(_:)), .left),
            (#selector(NSResponder.moveRight(_:)), #selector(NSResponder.moveRightAndModifySelection(_:)), .right),
            (#selector(NSResponder.moveWordLeft(_:)), #selector(NSResponder.moveWordLeftAndModifySelection(_:)), .wordLeft),
            (#selector(NSResponder.moveWordRight(_:)), #selector(NSResponder.moveWordRightAndModifySelection(_:)), .wordRight),
            (#selector(NSResponder.moveToLeftEndOfLine(_:)),
             #selector(NSResponder.moveToLeftEndOfLineAndModifySelection(_:)), .start),
            (#selector(NSResponder.moveToRightEndOfLine(_:)),
             #selector(NSResponder.moveToRightEndOfLineAndModifySelection(_:)), .end),
            (#selector(NSResponder.moveToBeginningOfLine(_:)),
             #selector(NSResponder.moveToBeginningOfLineAndModifySelection(_:)), .start),
            (#selector(NSResponder.moveToEndOfLine(_:)),
             #selector(NSResponder.moveToEndOfLineAndModifySelection(_:)), .end),
            (#selector(NSResponder.moveUp(_:)), #selector(NSResponder.moveUpAndModifySelection(_:)), .up),
            (#selector(NSResponder.moveDown(_:)), #selector(NSResponder.moveDownAndModifySelection(_:)), .down),
            (#selector(NSResponder.moveToBeginningOfDocument(_:)),
             #selector(NSResponder.moveToBeginningOfDocumentAndModifySelection(_:)), .documentStart),
            (#selector(NSResponder.moveToEndOfDocument(_:)),
             #selector(NSResponder.moveToEndOfDocumentAndModifySelection(_:)), .documentEnd),
        ]
        if let found = movements.first(where: { $0.0 == selector || $0.1 == selector }) {
            deliver(.move(found.2, extending: found.1 == selector))
            return
        }
        switch selector {
        case #selector(NSResponder.deleteBackward(_:)): deliver(.deleteBackward)
        case #selector(NSResponder.deleteForward(_:)): deliver(.delete(.right))
        case #selector(NSResponder.deleteWordBackward(_:)): deliver(.delete(.wordLeft))
        case #selector(NSResponder.deleteWordForward(_:)): deliver(.delete(.wordRight))
        case #selector(NSResponder.deleteToBeginningOfLine(_:)): deliver(.delete(.start))
        case #selector(NSResponder.deleteToEndOfLine(_:)): deliver(.delete(.end))
        case #selector(NSResponder.selectAll(_:)): deliver(.selectAll)
        case #selector(NSResponder.insertNewline(_:)), #selector(NSResponder.insertNewlineIgnoringFieldEditor(_:)):
            deliver(.submit)
        case #selector(NSResponder.cancelOperation(_:)): _ = perform(_KeyShortcut("\u{1b}", modifiers: []))
        case #selector(NSResponder.insertTab(_:)): deliver(.focusNext)
        case #selector(NSResponder.insertBacktab(_:)): deliver(.focusPrevious)
        default: break
        }
    }

    /// Writes the current selection to the pasteboard, returning whether the system accepted it.
    var writePasteboardString: ((String) -> Bool)?

    private func copySelection() -> Bool {
        guard let selected = selectedText() else { return false }
        if let writePasteboardString {
            return writePasteboardString(selected)
        }
        pasteboard.clearContents()
        return pasteboard.setString(selected, forType: .string)
    }

    @objc public func copy(_ sender: Any?) {
        guard selectedText() != nil else {
            _ = sendKey(.command("c"))
            return
        }
        _ = copySelection()
    }

    @objc public func cut(_ sender: Any?) {
        guard canEditText, selectedText() != nil else {
            _ = sendKey(.command("x"))
            return
        }
        if copySelection() {
            deliver(.deleteBackward)
        }
    }

    @objc public func paste(_ sender: Any?) {
        if canEditText, let string = pasteboard.string(forType: .string) {
            deliver(.paste(string))
        } else {
            _ = sendKey(.command("v"))
        }
    }

    public override func selectAll(_ sender: Any?) {
        deliver(.selectAll)
    }

    @objc public func undo(_ sender: Any?) {
        deliver(.undo)
    }

    @objc public func redo(_ sender: Any?) {
        deliver(.redo)
    }

    @objc open override func cancelOperation(_ sender: Any?) {
        if !hasMarkedText() && perform(_KeyShortcut("\u{1b}", modifiers: [])) { return }
        nextResponder?.tryToPerform(#selector(NSResponder.cancelOperation(_:)), with: sender)
    }

    /// The editing shortcuts, which otherwise only arrive through the Edit menu of an app that has one, and then
    /// those of the views.
    open override func performKeyEquivalent(with event: NSEvent) -> Bool {
        let flags = event.modifierFlags.intersection([.command, .option, .control, .shift])
        guard let typed = event.charactersIgnoringModifiers?.first else { return super.performKeyEquivalent(with: event) }
        if hasKeyboard && !hasMarkedText() && edit(typed.lowercased(), flags) { return true }
        // Enter on the keypad is Return, and Shift turns Tab into another character.
        let key: Character = typed == "\u{3}" ? "\r" : typed == "\u{19}" ? "\t" : typed
        let modifiers = modifiers(of: event)
        // While an input method is composing, the keys are its own.
        if !hasMarkedText() && perform(_KeyShortcut(key, modifiers: modifiers)) { return true }
        return super.performKeyEquivalent(with: event)
    }

    private func edit(_ key: String, _ flags: NSEvent.ModifierFlags) -> Bool {
        if flags == [.command, .shift] && key == "z" {
            redo(nil)
            return true
        }
        guard flags == .command else { return false }
        switch key {
        case "z": undo(nil)
        case "a": selectAll(nil)
        case "c": copy(nil)
        case "x": cut(nil)
        case "v": paste(nil)
        default: return false
        }
        return true
    }

    /// Whether the Edit menu's items have something to act on.
    public func validateMenuItem(_ menuItem: NSMenuItem) -> Bool {
        switch menuItem.action {
        case #selector(copy(_:)): selectedText() != nil || hasFocusedView
        case #selector(cut(_:)): canEditText && selectedText() != nil || hasFocusedView
        case #selector(paste(_:)): canEditText && pasteboard.string(forType: .string) != nil || hasFocusedView
        case #selector(undo(_:)), #selector(redo(_:)): canEditText
        case #selector(NSResponder.selectAll(_:)): hasKeyboard
        default: true
        }
    }

    /// Whether a text input has the keyboard.
    var hasKeyboard: Bool { false }
    var canEditText: Bool { hasKeyboard }
    /// Whether a view that is not a text input has it, which may copy and paste things of its own.
    var hasFocusedView: Bool { false }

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
