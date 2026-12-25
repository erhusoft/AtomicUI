import Foundation
import Observation
import struct AtomicGraphics.CGPoint
@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
import UniformTypeIdentifiers
#endif

// MARK: - Taps and presses

nonisolated extension View {
    /// Runs `action` with where this view was tapped `count` times (`SwiftUI.View.onTapGesture(count:coordinateSpace:perform:)`).
    nonisolated public func onTapGesture(
        count: Int = 1, coordinateSpace: some CoordinateSpaceProtocol, perform action: @escaping (SpatialTapGesture.Value) -> Void
    ) -> some View {
        gesture(SpatialTapGesture(count: count, coordinateSpace: coordinateSpace).onEnded(action))
    }

    /// (`SwiftUI.View.onTapGesture(count:coordinateSpace:perform:)`)
    @_disfavoredOverload
    nonisolated public func onTapGesture(
        count: Int = 1, coordinateSpace: CoordinateSpace = .local, perform action: @escaping (SpatialTapGesture.Value) -> Void
    ) -> some View {
        gesture(SpatialTapGesture(count: count, coordinateSpace: coordinateSpace).onEnded(action))
    }

    /// Runs `action` after a long press, telling `onPressingChanged` when it starts and ends
    /// (`SwiftUI.View.onLongPressGesture(minimumDuration:maximumDistance:perform:onPressingChanged:)`).
    public func onLongPressGesture(
        minimumDuration: Double = 0.5, maximumDistance: Double = 10, perform action: @escaping () -> Void,
        onPressingChanged: ((Bool) -> Void)?
    ) -> some View {
        onLongPressGesture(minimumDuration: minimumDuration, maximumDistance: maximumDistance, pressing: onPressingChanged,
                           perform: action)
    }
}

// MARK: - Pointer

/// The visual style of a pointer (`SwiftUI.PointerStyle`).
public struct PointerStyle: Sendable, Hashable {
    let cursor: _PointerCursor

    public func hash(into hasher: inout Hasher) { hasher.combine(String(describing: cursor)) }

    public static let `default` = PointerStyle(cursor: .arrow)
    public static let horizontalText = PointerStyle(cursor: .iBeam)
    public static let verticalText = PointerStyle(cursor: .verticalIBeam)
    public static let rectSelection = PointerStyle(cursor: .crosshair)
    public static let grabIdle = PointerStyle(cursor: .openHand)
    public static let grabActive = PointerStyle(cursor: .closedHand)
    public static let link = PointerStyle(cursor: .pointingHand)
    public static let zoomIn = PointerStyle(cursor: .zoomIn)
    public static let zoomOut = PointerStyle(cursor: .zoomOut)
    public static let columnResize = PointerStyle(cursor: .resizeLeftRight)
    public static let rowResize = PointerStyle(cursor: .resizeUpDown)

    /// For a column that can only grow or shrink one way.
    public static func columnResize(directions: HorizontalDirection.Set) -> PointerStyle {
        PointerStyle(cursor: directions == .leading ? .resizeLeft : directions == .trailing ? .resizeRight : .resizeLeftRight)
    }

    public static func rowResize(directions: VerticalDirection.Set) -> PointerStyle {
        PointerStyle(cursor: directions == .up ? .resizeUp : directions == .down ? .resizeDown : .resizeUpDown)
    }

    /// For the edge or corner of a frame. The system has no diagonal pointer apps can use, so a corner takes the one of
    /// its side.
    public static func frameResize(
        position: FrameResizePosition, directions: FrameResizeDirection.Set = .all
    ) -> PointerStyle {
        switch position {
        case .top, .bottom: rowResize
        default: columnResize
        }
    }
}

/// A side or corner of a frame (`SwiftUI.FrameResizePosition`).
public enum FrameResizePosition: Int8, CaseIterable, Hashable, Sendable {
    case top, leading, bottom, trailing, topLeading, topTrailing, bottomLeading, bottomTrailing
}

/// Whether a frame grows or shrinks (`SwiftUI.FrameResizeDirection`).
public enum FrameResizeDirection: Int8, CaseIterable, Hashable, Sendable {
    case inward, outward

    public struct Set: OptionSet, Hashable, Sendable {
        public let rawValue: Int8
        public init(rawValue: Int8) { self.rawValue = rawValue }
        public init(_ direction: FrameResizeDirection) { self.init(rawValue: 1 << direction.rawValue) }

        public static let inward = Set(.inward)
        public static let outward = Set(.outward)
        public static let all: Set = [.inward, .outward]
    }
}

nonisolated extension View {
    /// Shows the pointer in `style` over this view (`SwiftUI.View.pointerStyle(_:)`).
    @ViewBuilder nonisolated public func pointerStyle(_ style: PointerStyle?) -> some View {
        if let style { _pointerCursor(style.cursor) } else { self }
    }

    /// Hides the pointer over this view (`SwiftUI.View.pointerVisibility(_:)`).
    @ViewBuilder nonisolated public func pointerVisibility(_ visibility: Visibility) -> some View {
        if visibility == .hidden { _pointerCursor(.hidden) } else { self }
    }
}

// MARK: - Keyboard commands

nonisolated extension View {
    /// Runs `action` when Escape is pressed while this view or one inside has the keyboard
    /// (`SwiftUI.View.onExitCommand(perform:)`).
    nonisolated public func onExitCommand(perform action: (() -> Void)?) -> some View {
        onCommandKey(["\u{1b}"], modifiers: [], action.map { run in { _ in run() } })
    }

    /// Runs `action` when Delete is pressed while this view or one inside has the keyboard
    /// (`SwiftUI.View.onDeleteCommand(perform:)`).
    nonisolated public func onDeleteCommand(perform action: (() -> Void)?) -> some View {
        onCommandKey(["\u{7f}", "\u{8}", "\u{f728}"], modifiers: [], action.map { run in { _ in run() } })
    }

    /// Runs `action` with the arrow pressed while this view or one inside has the keyboard
    /// (`SwiftUI.View.onMoveCommand(perform:)`).
    nonisolated public func onMoveCommand(perform action: ((MoveCommandDirection) -> Void)?) -> some View {
        let directions: [Character: MoveCommandDirection] = [
            "\u{f700}": .up, "\u{f701}": .down, "\u{f702}": .left, "\u{f703}": .right,
        ]
        return onCommandKey(Array(directions.keys), modifiers: [], action.map { run in
            { key in directions[key].map(run) }
        })
    }

    nonisolated fileprivate func onCommandKey(
        _ keys: [Character], modifiers: EventModifiers, _ action: ((Character) -> Void)?
    ) -> some View {
        _onKeyInput { input in
            guard let action, input.phase != .up, input.modifiers == modifiers, keys.contains(input.key) else { return false }
            action(input.key)
            return true
        }
    }

    /// Calls `action` when the modifier keys of `mask` change (`SwiftUI.View.onModifierKeysChanged(mask:initial:_:)`).
    nonisolated public func onModifierKeysChanged(
        mask: EventModifiers = .all, initial: Bool = true, _ action: @escaping (_ old: EventModifiers, _ new: EventModifiers) -> Void
    ) -> some View {
        #if os(macOS) || os(Windows)
        modifier(ModifierKeysModifier(mask: mask, initial: initial, action: action))
        #else
        self
        #endif
    }
}

#if os(macOS)
private struct ModifierKeysModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let mask: EventModifiers
    let initial: Bool
    let action: (EventModifiers, EventModifiers) -> Void
    @State private var watcher = Watcher()

    final class Watcher {
        var monitor: Any?
        var last: EventModifiers = []
        deinit { if let monitor { NSEvent.removeMonitor(monitor) } }
    }

    func body(content: Content) -> some View {
        let watcher = watcher
        return content
            .onAppear {
                watcher.last = EventModifiers(NSEvent.modifierFlags).intersection(mask)
                if initial { action(watcher.last, watcher.last) }
                watcher.monitor = NSEvent.addLocalMonitorForEvents(matching: .flagsChanged) { [weak watcher] event in
                    guard let watcher else { return event }
                    let now = EventModifiers(event.modifierFlags).intersection(mask), before = watcher.last
                    watcher.last = now
                    if now != before { action(before, now) }
                    return event
                }
            }
            .onDisappear {
                if let monitor = watcher.monitor { NSEvent.removeMonitor(monitor) }
                watcher.monitor = nil
            }
    }
}
#elseif os(Windows)
import AtomicKit

private struct ModifierKeysModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let mask: EventModifiers
    let initial: Bool
    let action: (EventModifiers, EventModifiers) -> Void
    @State private var watcher = Watcher()

    final class Watcher: @unchecked Sendable {
        var observer: (any NSObjectProtocol)?
        var last: EventModifiers = []
        var action: ((EventModifiers, EventModifiers) -> Void)?
        deinit { if let observer { NotificationCenter.default.removeObserver(observer) } }
    }

    func body(content: Content) -> some View {
        let watcher = watcher, mask = mask, initial = initial, action = action
        return content
            .onAppear {
                MainActor.assumeIsolated {
                    watcher.action = action
                    watcher.last = EventModifiers(WindowsKeyboard.modifiers).intersection(mask)
                    if initial { action(watcher.last, watcher.last) }
                    watcher.observer = NotificationCenter.default.addObserver(
                        forName: NSApplication.didUpdateNotification, object: nil, queue: nil
                    ) { [weak watcher] _ in
                        MainActor.assumeIsolated {
                            guard let watcher else { return }
                            let now = EventModifiers(WindowsKeyboard.modifiers).intersection(mask), before = watcher.last
                            watcher.last = now
                            if now != before { watcher.action?(before, now) }
                        }
                    }
                }
            }
            .onDisappear {
                if let observer = watcher.observer { NotificationCenter.default.removeObserver(observer) }
                watcher.observer = nil
                watcher.action = nil
            }
    }
}
#endif

#if os(macOS)

extension EventModifiers {
    init(_ flags: NSEvent.ModifierFlags) {
        self = []
        if flags.contains(.command) { insert(.command) }
        if flags.contains(.shift) { insert(.shift) }
        if flags.contains(.option) { insert(.option) }
        if flags.contains(.control) { insert(.control) }
        if flags.contains(.capsLock) { insert(.capsLock) }
    }
}

nonisolated extension View {
    /// Puts the items `payloadAction` gives on the pasteboard when Copy is chosen while this view or one inside has the
    /// keyboard (`SwiftUI.View.onCopyCommand(perform:)`).
    nonisolated public func onCopyCommand(perform payloadAction: (() -> [NSItemProvider])?) -> some View {
        onCommandKey(["c"], modifiers: .command, payloadAction.map { make in { _ in write(make()) } })
    }

    /// The same for Cut (`SwiftUI.View.onCutCommand(perform:)`).
    nonisolated public func onCutCommand(perform payloadAction: (() -> [NSItemProvider])?) -> some View {
        onCommandKey(["x"], modifiers: .command, payloadAction.map { make in { _ in write(make()) } })
    }

    /// Calls `payloadAction` with what there is of the types when Paste is chosen while this view or one inside has the
    /// keyboard (`SwiftUI.View.onPasteCommand(of:perform:)`).
    nonisolated public func onPasteCommand(
        of supportedContentTypes: [UTType], perform payloadAction: @escaping ([NSItemProvider]) -> Void
    ) -> some View {
        onPasteCommand(of: supportedContentTypes, validator: { $0 }, perform: payloadAction)
    }

    /// The same with what `validator` makes of it, or nothing when it makes none
    /// (`SwiftUI.View.onPasteCommand(of:validator:perform:)`).
    nonisolated public func onPasteCommand<Payload>(
        of supportedContentTypes: [UTType], validator: @escaping ([NSItemProvider]) -> Payload?,
        perform payloadAction: @escaping (Payload) -> Void
    ) -> some View {
        _onKeyInput { input in
            guard input.phase == .down, input.modifiers == .command, input.key == "v" else { return false }
            let found = _Pasteboards.providers(of: supportedContentTypes)
            guard !found.isEmpty, let payload = validator(found) else { return false }
            payloadAction(payload)
            return true
        }
    }

    /// (`SwiftUI.View.onPasteCommand(of:perform:)`, with the names of the types)
    @_disfavoredOverload
    nonisolated public func onPasteCommand(
        of supportedTypes: [String], perform payloadAction: @escaping ([NSItemProvider]) -> Void
    ) -> some View {
        onPasteCommand(of: supportedTypes.map { UTType($0) ?? UTType(importedAs: $0) }, perform: payloadAction)
    }

    /// (`SwiftUI.View.onPasteCommand(of:validator:perform:)`, with the names of the types)
    @_disfavoredOverload
    nonisolated public func onPasteCommand<Payload>(
        of supportedTypes: [String], validator: @escaping ([NSItemProvider]) -> Payload?,
        perform payloadAction: @escaping (Payload) -> Void
    ) -> some View {
        onPasteCommand(of: supportedTypes.map { UTType($0) ?? UTType(importedAs: $0) }, validator: validator,
                       perform: payloadAction)
    }

    /// Puts `payload` on the pasteboard when Copy is chosen (`SwiftUI.View.copyable(_:)`).
    nonisolated public func copyable<T: Transferable & Sendable>(_ payload: @autoclosure @escaping () -> [T]) -> some View {
        onCopyCommand { itemProviders(of: _DragPayload(items: payload())) }
    }

    /// Puts what `action` takes away on the pasteboard when Cut is chosen (`SwiftUI.View.cuttable(for:action:)`).
    nonisolated public func cuttable<T: Transferable & Sendable>(
        for payloadType: T.Type = T.self, action: @escaping () -> [T]
    ) -> some View {
        onCutCommand { itemProviders(of: _DragPayload(items: action())) }
    }

    /// Hands the values pasted in this view to `action`
    /// (`SwiftUI.View.pasteDestination(for:action:validator:)`).
    nonisolated public func pasteDestination<T: Transferable & Sendable>(
        for payloadType: T.Type = T.self, action: @escaping ([T]) -> Void, validator: @escaping ([T]) -> [T] = { $0 }
    ) -> some View {
        let hand: ([T]) -> Void = { values in
            let valid = validator(values)
            if !valid.isEmpty { action(valid) }
        }
        let done = Unchecked(value: hand)
        return onPasteCommand(of: contentTypes(of: T.self)) { providers in
            load(T.self, from: providers) { done.value($0) }
        }
    }
}

private struct Unchecked<Value>: @unchecked Sendable { let value: Value }

/// Puts what `providers` carry on the general pasteboard, once it is read.
private func write(_ providers: [NSItemProvider]) {
    guard !providers.isEmpty else { return }
    let pasteboard = AppKit.NSPasteboard.general
    pasteboard.clearContents()
    for provider in providers {
        for type in provider.registeredTypeIdentifiers {
            provider.loadDataRepresentation(forTypeIdentifier: type) { data, _ in
                guard let data else { return }
                DispatchQueue.main.async {
                    AppKit.NSPasteboard.general.addTypes([.init(type)], owner: nil)
                    AppKit.NSPasteboard.general.setData(data, forType: .init(type))
                }
            }
        }
    }
}
#endif

// MARK: - Submitting

private struct SubmitLabelKey: EnvironmentKey { static let defaultValue = SubmitLabel.return }

extension EnvironmentValues {
    var _submitLabel: SubmitLabel {
        get { self[SubmitLabelKey.self] }
        set { self[SubmitLabelKey.self] = newValue }
    }
}

nonisolated extension View {
    /// Runs `action` when a text input or a search field inside is submitted (`SwiftUI.View.onSubmit(of:_:)`).
    nonisolated public func onSubmit(of triggers: SubmitTriggers, _ action: @escaping () -> Void) -> some View {
        _onSubmit(triggers: triggers.rawValue, action)
    }

    /// Names the key of a software keyboard that submits, which a Mac has not (`SwiftUI.View.submitLabel(_:)`).
    nonisolated public func submitLabel(_ submitLabel: SubmitLabel) -> some View { environment(\._submitLabel, submitLabel) }
}

// MARK: - Feedback

/// A type that represents haptic or sensory feedback patterns (`SwiftUI.SensoryFeedback`).
public struct SensoryFeedback: Sendable, Hashable {
    enum Kind: Hashable {
        case success, warning, error, selection, increase, decrease, start, stop, alignment, levelChange, impact, pathComplete
    }

    /// How heavy what collides is (`SwiftUI.SensoryFeedback.Weight`).
    public struct Weight: Sendable, Hashable {
        let rawValue: Int
        public static let light = Weight(rawValue: 0)
        public static let medium = Weight(rawValue: 1)
        public static let heavy = Weight(rawValue: 2)
    }

    /// How much what collides gives way (`SwiftUI.SensoryFeedback.Flexibility`).
    public struct Flexibility: Sendable, Hashable {
        let rawValue: Int
        public static let rigid = Flexibility(rawValue: 0)
        public static let solid = Flexibility(rawValue: 1)
        public static let soft = Flexibility(rawValue: 2)
    }

    let kind: Kind
    var weight = Weight.medium
    var flexibility: Flexibility?
    var intensity = 1.0

    public static let success = SensoryFeedback(kind: .success)
    public static let warning = SensoryFeedback(kind: .warning)
    public static let error = SensoryFeedback(kind: .error)
    public static let selection = SensoryFeedback(kind: .selection)
    public static let increase = SensoryFeedback(kind: .increase)
    public static let decrease = SensoryFeedback(kind: .decrease)
    public static let start = SensoryFeedback(kind: .start)
    public static let stop = SensoryFeedback(kind: .stop)
    public static let alignment = SensoryFeedback(kind: .alignment)
    public static let levelChange = SensoryFeedback(kind: .levelChange)
    public static let pathComplete = SensoryFeedback(kind: .pathComplete)
    public static let impact = SensoryFeedback(kind: .impact)

    public static func impact(weight: Weight = .medium, intensity: Double = 1) -> SensoryFeedback {
        SensoryFeedback(kind: .impact, weight: weight, intensity: intensity)
    }

    public static func impact(flexibility: Flexibility, intensity: Double = 1) -> SensoryFeedback {
        SensoryFeedback(kind: .impact, flexibility: flexibility, intensity: intensity)
    }

    /// Plays it. A Mac's trackpad has only two of these patterns; the others play nothing, as in SwiftUI.
    func play() {
        #if os(macOS)
        switch kind {
        case .alignment: NSHapticFeedbackManager.defaultPerformer.perform(.alignment, performanceTime: .default)
        case .levelChange: NSHapticFeedbackManager.defaultPerformer.perform(.levelChange, performanceTime: .default)
        default: break
        }
        #endif
    }
}

nonisolated extension View {
    /// Plays `feedback` when `trigger` changes (`SwiftUI.View.sensoryFeedback(_:trigger:)`).
    nonisolated public func sensoryFeedback<T: Equatable>(_ feedback: SensoryFeedback, trigger: T) -> some View {
        sensoryFeedback(trigger: trigger) { _, _ in feedback }
    }

    /// Plays `feedback` when `trigger` changes in a way that `condition` accepts
    /// (`SwiftUI.View.sensoryFeedback(_:trigger:condition:)`).
    nonisolated public func sensoryFeedback<T: Equatable>(
        _ feedback: SensoryFeedback, trigger: T, condition: @escaping (_ oldValue: T, _ newValue: T) -> Bool
    ) -> some View {
        sensoryFeedback(trigger: trigger) { condition($0, $1) ? feedback : nil }
    }

    /// Plays what `feedback` gives when `trigger` changes (`SwiftUI.View.sensoryFeedback(trigger:_:)`).
    nonisolated public func sensoryFeedback<T: Equatable>(
        trigger: T, _ feedback: @escaping (_ oldValue: T, _ newValue: T) -> SensoryFeedback?
    ) -> some View {
        onChange(of: trigger) { feedback($0, $1)?.play() }
    }
}

// MARK: - Focused values

/// The values that the view with the keyboard, and the scene in front, offer to the rest of the app.
@Observable final class _FocusedValuesStore: @unchecked Sendable {
    static let shared = _FocusedValuesStore()

    private struct Entry {
        let owner: ObjectIdentifier
        let set: (inout FocusedValues) -> Void
    }

    private var scene: [Entry] = []
    private var focused: [Entry] = []

    /// All of them; the ones of the focused view win, and among them those of the innermost view.
    var values: FocusedValues {
        var values = FocusedValues()
        for entry in scene + focused { entry.set(&values) }
        return values
    }

    func put(_ set: ((inout FocusedValues) -> Void)?, of owner: AnyObject, inScene: Bool) {
        let id = ObjectIdentifier(owner)
        var entries = inScene ? scene : focused
        if let index = entries.firstIndex(where: { $0.owner == id }) {
            if let set { entries[index] = Entry(owner: id, set: set) } else { entries.remove(at: index) }
        } else if let set {
            entries.append(Entry(owner: id, set: set))
        } else {
            return
        }
        if inScene { scene = entries } else { focused = entries }
    }
}

private struct FocusedValueModifier<Value>: _RemoveGlobalActorIsolation, ViewModifier {
    let inScene: Bool
    let value: Value
    let set: (inout FocusedValues) -> Void
    @State private var owner = Owner()

    final class Owner {
        var isActive = false
        var last: Any?
    }

    private func changed(from last: Any?) -> Bool {
        guard let new = value as? any Equatable else { return true }
        func same<T: Equatable>(_ new: T) -> Bool { last as? T == new }
        return !same(new)
    }

    func body(content: Content) -> some View {
        let owner = owner, store = _FocusedValuesStore.shared
        if owner.isActive, changed(from: owner.last) {
            owner.last = value
            // Not while the views are being made.
            nonisolated(unsafe) let put = { if owner.isActive { store.put(set, of: owner, inScene: inScene) } }
            DispatchQueue.main.async { put() }
        }
        func activate(_ active: Bool) {
            owner.isActive = active
            owner.last = active ? value : nil
            store.put(active ? set : nil, of: owner, inScene: inScene)
        }
        return content
            ._onFocusWithin { if !inScene { activate($0) } }
            .onAppear { if inScene { activate(true) } }
            .onDisappear { activate(false) }
    }
}

nonisolated extension View {
    /// Offers `value` to the rest of the app while this view or one inside has the keyboard
    /// (`SwiftUI.View.focusedValue(_:_:)`).
    nonisolated public func focusedValue<Value>(_ keyPath: WritableKeyPath<FocusedValues, Value?>, _ value: Value) -> some View {
        modifier(FocusedValueModifier(inScene: false, value: value) { $0[keyPath: keyPath] = value })
    }

    /// (`SwiftUI.View.focusedValue(_:_:)`)
    @_disfavoredOverload
    nonisolated public func focusedValue<Value>(_ keyPath: WritableKeyPath<FocusedValues, Value?>, _ value: Value?) -> some View {
        modifier(FocusedValueModifier(inScene: false, value: value) { $0[keyPath: keyPath] = value })
    }

    /// Offers an observable object while this view or one inside has the keyboard (`SwiftUI.View.focusedValue(_:)`).
    nonisolated public func focusedValue<T: AnyObject & Observable>(_ object: T?) -> some View {
        modifier(FocusedValueModifier(inScene: false, value: object.map { ObjectIdentifier($0) }) { $0.setObject(object) })
    }

    /// Offers `value` to the rest of the app while the scene of this view is there
    /// (`SwiftUI.View.focusedSceneValue(_:_:)`).
    nonisolated public func focusedSceneValue<T>(_ keyPath: WritableKeyPath<FocusedValues, T?>, _ value: T) -> some View {
        modifier(FocusedValueModifier(inScene: true, value: value) { $0[keyPath: keyPath] = value })
    }

    /// (`SwiftUI.View.focusedSceneValue(_:_:)`)
    @_disfavoredOverload
    nonisolated public func focusedSceneValue<T>(_ keyPath: WritableKeyPath<FocusedValues, T?>, _ value: T?) -> some View {
        modifier(FocusedValueModifier(inScene: true, value: value) { $0[keyPath: keyPath] = value })
    }

    /// (`SwiftUI.View.focusedSceneValue(_:)`)
    nonisolated public func focusedSceneValue<T: AnyObject & Observable>(_ object: T?) -> some View {
        modifier(FocusedValueModifier(inScene: true, value: object.map { ObjectIdentifier($0) }) { $0.setObject(object) })
    }

    /// (`SwiftUI.View.focusedObject(_:)`)
    nonisolated public func focusedObject<T: ObservableObject>(_ object: T?) -> some View {
        modifier(FocusedValueModifier(inScene: false, value: object.map { ObjectIdentifier($0) }) { $0.setObject(object) })
    }

    /// (`SwiftUI.View.focusedSceneObject(_:)`)
    nonisolated public func focusedSceneObject<T: ObservableObject>(_ object: T?) -> some View {
        modifier(FocusedValueModifier(inScene: true, value: object.map { ObjectIdentifier($0) }) { $0.setObject(object) })
    }

    /// Groups the views inside for the arrow keys to move among them, which here go through Tab
    /// (`SwiftUI.View.focusSection()`).
    nonisolated public func focusSection() -> some View { self }
}

/// A property wrapper for reading a value from the current focus state (`SwiftUI.FocusedValue`).
@propertyWrapper
public struct FocusedValue<Value>: DynamicProperty {
    private let read: (FocusedValues) -> Value?

    public init(_ keyPath: KeyPath<FocusedValues, Value?>) {
        read = { $0[keyPath: keyPath] }
    }

    /// The observable object of a type.
    public init(_ objectType: Value.Type) where Value: AnyObject & Observable {
        read = { $0.object(objectType) }
    }

    public var wrappedValue: Value? { read(_FocusedValuesStore.shared.values) }
}

/// A property wrapper for reading and writing a binding from the current focus state (`SwiftUI.FocusedBinding`).
@propertyWrapper
public struct FocusedBinding<Value>: DynamicProperty {
    public var keyPath: KeyPath<FocusedValues, Binding<Value>?>

    public init(_ keyPath: KeyPath<FocusedValues, Binding<Value>?>) {
        self.keyPath = keyPath
    }

    private var binding: Binding<Value>? { _FocusedValuesStore.shared.values[keyPath: keyPath] }

    public var wrappedValue: Value? {
        get { binding?.wrappedValue }
        nonmutating set { if let newValue { binding?.wrappedValue = newValue } }
    }

    public var projectedValue: Binding<Value?> {
        let keyPath = keyPath
        func binding() -> Binding<Value>? { _FocusedValuesStore.shared.values[keyPath: keyPath] }
        return Binding(get: { binding()?.wrappedValue }, set: { if let value = $0 { binding()?.wrappedValue = value } })
    }
}

/// A property wrapper for an observable object in focus (`SwiftUI.FocusedObject`).
@propertyWrapper
public struct FocusedObject<ObjectType: ObservableObject>: DynamicProperty {
    public init() {}
    public init(_ objectType: ObjectType.Type) {}

    public var wrappedValue: ObjectType? { _FocusedValuesStore.shared.values.object(ObjectType.self) }
}
