import Foundation
@_spi(Host) import AtomicCore

// MARK: - Rotors

/// A list that the system has a name of its own for (`SwiftUI.AccessibilitySystemRotor`).
public struct AccessibilitySystemRotor: Hashable, Sendable {
    let name: String

    public static func links(visited: Bool) -> AccessibilitySystemRotor { .init(name: visited ? "links.visited" : "links") }
    public static var links: AccessibilitySystemRotor { .init(name: "links") }

    public static func headings(level: AccessibilityHeadingLevel) -> AccessibilitySystemRotor {
        .init(name: level == .unspecified ? "headings" : "h\(level.rawValue)")
    }
    public static var headings: AccessibilitySystemRotor { .init(name: "headings") }

    public static var boldText: AccessibilitySystemRotor { .init(name: "boldText") }
    public static var italicText: AccessibilitySystemRotor { .init(name: "italicText") }
    public static var underlineText: AccessibilitySystemRotor { .init(name: "underlineText") }
    public static var misspelledWords: AccessibilitySystemRotor { .init(name: "misspelledWords") }
    public static var images: AccessibilitySystemRotor { .init(name: "images") }
    public static var textFields: AccessibilitySystemRotor { .init(name: "textFields") }
    public static var tables: AccessibilitySystemRotor { .init(name: "tables") }
    public static var lists: AccessibilitySystemRotor { .init(name: "lists") }
    public static var landmarks: AccessibilitySystemRotor { .init(name: "landmarks") }
}

/// The entries that a piece of rotor content gives.
public struct _AccessibilityRotorEntryOutputs {
    var entries: [_AccessibilityRotor.Entry] = []
}

/// What a rotor lists (`SwiftUI.AccessibilityRotorContent`).
@MainActor @preconcurrency public protocol AccessibilityRotorContent {
    associatedtype Body: AccessibilityRotorContent
    @AccessibilityRotorContentBuilder var body: Body { get }

    func _makeEntries() -> _AccessibilityRotorEntryOutputs
}

extension AccessibilityRotorContent {
    public func _makeEntries() -> _AccessibilityRotorEntryOutputs { body._makeEntries() }
}

extension AccessibilityRotorContent where Body == Self {
    public var body: Self { self }
}

extension Never: AccessibilityRotorContent {}

/// A place that a rotor goes to (`SwiftUI.AccessibilityRotorEntry`).
public struct AccessibilityRotorEntry<ID: Hashable>: AccessibilityRotorContent {
    public typealias Body = Self
    let entry: _AccessibilityRotor.Entry

    private init(_ label: Text?, _ target: _AccessibilityRotor.Entry.Target, _ textRange: Range<String.Index>?,
                 _ prepare: @escaping () -> Void) {
        entry = .init(label: label?.rawString, target: target, textRange: textRange, prepare: prepare)
    }

    /// Goes to the view with an identifier.
    public init(_ label: Text, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {
        self.init(label, .id(AnyHashable(id)), textRange, prepare)
    }
    public init(_ labelKey: LocalizedStringKey, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {
        self.init(Text(labelKey), id: id, textRange: textRange, prepare: prepare)
    }
    @_disfavoredOverload
    public init(_ label: LocalizedStringResource, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {
        self.init(Text(label), id: id, textRange: textRange, prepare: prepare)
    }
    @_disfavoredOverload
    public init<L: StringProtocol>(_ label: L, id: ID, textRange: Range<String.Index>? = nil, prepare: @escaping () -> Void = {}) {
        self.init(Text(label), id: id, textRange: textRange, prepare: prepare)
    }

    /// Goes to the view that `accessibilityRotorEntry(id:in:)` marks.
    public init(_ label: Text, id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
                prepare: @escaping () -> Void = {}) {
        self.init(label, .named(_NamespacedID(id, in: namespace)), textRange, prepare)
    }
    public init(_ labelKey: LocalizedStringKey, id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
                prepare: @escaping () -> Void = {}) {
        self.init(Text(labelKey), id: id, in: namespace, textRange: textRange, prepare: prepare)
    }
    @_disfavoredOverload
    public init(_ label: LocalizedStringResource, id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
                prepare: @escaping () -> Void = {}) {
        self.init(Text(label), id: id, in: namespace, textRange: textRange, prepare: prepare)
    }
    @_disfavoredOverload
    public init<L: StringProtocol>(_ label: L, _ id: ID, in namespace: Namespace.ID, textRange: Range<String.Index>? = nil,
                                   prepare: @escaping () -> Void = {}) {
        self.init(Text(label), id: id, in: namespace, textRange: textRange, prepare: prepare)
    }

    /// Goes to part of the text of the view with the rotor.
    public init(_ label: Text? = nil, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}) where ID == Never {
        self.init(label, .own, textRange, prepare)
    }
    public init(_ labelKey: LocalizedStringKey, textRange: Range<String.Index>, prepare: @escaping () -> Void = {}) {
        self.init(Text(labelKey), .own, textRange, prepare)
    }
    @_disfavoredOverload
    public init(_ label: LocalizedStringResource, textRange: Range<String.Index>, prepare: @escaping () -> Void = {})
    where ID == Never {
        self.init(Text(label), .own, textRange, prepare)
    }
    @_disfavoredOverload
    public init<L: StringProtocol>(_ label: L, textRange: Range<String.Index>, prepare: @escaping () -> Void = {})
    where ID == Never {
        self.init(Text(label), .own, textRange, prepare)
    }

    public func _makeEntries() -> _AccessibilityRotorEntryOutputs { .init(entries: [entry]) }
}

extension ForEach: AccessibilityRotorContent where Content: AccessibilityRotorContent {
    public typealias Body = Self

    public init(_ data: Data, id: KeyPath<Data.Element, ID>,
                @AccessibilityRotorContentBuilder content: @escaping (Data.Element) -> Content) {
        self.init(_data: data, id: id, content: content)
    }

    public init(_ data: Data, @AccessibilityRotorContentBuilder content: @escaping (Data.Element) -> Content)
    where Data.Element: Identifiable, ID == Data.Element.ID {
        self.init(_data: data, id: \.id, content: content)
    }

    public func _makeEntries() -> _AccessibilityRotorEntryOutputs {
        .init(entries: data.flatMap { content($0)._makeEntries().entries })
    }
}

extension Group: AccessibilityRotorContent where Content: AccessibilityRotorContent {
    public typealias Body = Self

    public init(@AccessibilityRotorContentBuilder content: () -> Content) { self.init(_content: content()) }

    public func _makeEntries() -> _AccessibilityRotorEntryOutputs { content._makeEntries() }
}

/// Several pieces of rotor content, one after another.
public struct _AccessibilityRotorSequence: AccessibilityRotorContent {
    public typealias Body = Self
    let pieces: [any AccessibilityRotorContent]

    public func _makeEntries() -> _AccessibilityRotorEntryOutputs {
        .init(entries: pieces.flatMap { $0._makeEntries().entries })
    }
}

/// Builds what a rotor lists (`SwiftUI.AccessibilityRotorContentBuilder`).
@MainActor @preconcurrency @resultBuilder public struct AccessibilityRotorContentBuilder {
    public static func buildExpression<Content: AccessibilityRotorContent>(_ content: Content) -> Content { content }

    public static func buildBlock<Content: AccessibilityRotorContent>(_ content: Content) -> some AccessibilityRotorContent {
        content
    }

    @_disfavoredOverload
    public static func buildBlock<each Content: AccessibilityRotorContent>(
        _ content: repeat each Content
    ) -> some AccessibilityRotorContent {
        var pieces: [any AccessibilityRotorContent] = []
        repeat pieces.append(each content)
        return _AccessibilityRotorSequence(pieces: pieces)
    }

    public static func buildIf<Content: AccessibilityRotorContent>(_ content: Content?) -> some AccessibilityRotorContent {
        _AccessibilityRotorSequence(pieces: content.map { [$0] } ?? [])
    }
}

/// Something that is only used where the platform asks for the entries, on the main thread.
private struct OnMainThread<Value>: @unchecked Sendable {
    let value: Value
}

nonisolated extension View {
    nonisolated private func rotor(_ rotor: _AccessibilityRotor) -> some View { _accessibility { $0.rotors = [rotor] } }

    nonisolated private func rotor<Content: AccessibilityRotorContent>(
        _ system: String?, _ label: String, _ entries: @escaping () -> Content
    ) -> some View {
        let source = OnMainThread(value: entries)
        return rotor(_AccessibilityRotor(system: system, label: label) {
            MainActor.assumeIsolated { OnMainThread(value: source.value()._makeEntries().entries) }.value
        })
    }

    nonisolated private func rotor<Model, ID: Hashable>(
        _ system: String?, _ label: String, _ models: [Model], _ id: KeyPath<Model, ID>, _ name: KeyPath<Model, String>
    ) -> some View {
        rotor(_AccessibilityRotor(system: system, label: label) {
            models.map { .init(label: $0[keyPath: name], target: .id(AnyHashable($0[keyPath: id]))) }
        })
    }

    nonisolated private func rotor(_ system: String?, _ label: String, _ ranges: [Range<String.Index>]) -> some View {
        rotor(_AccessibilityRotor(system: system, label: label) {
            ranges.map { .init(label: nil, target: .own, textRange: $0) }
        })
    }

    // MARK: The entries, one by one

    /// Lets a person go through the entries one by one (`SwiftUI.View.accessibilityRotor(_:entries:)`).
    nonisolated public func accessibilityRotor<Content: AccessibilityRotorContent>(
        _ label: Text, @AccessibilityRotorContentBuilder entries: @escaping () -> Content
    ) -> some View { rotor(nil, label.rawString, entries) }
    nonisolated public func accessibilityRotor<Content: AccessibilityRotorContent>(
        _ systemRotor: AccessibilitySystemRotor, @AccessibilityRotorContentBuilder entries: @escaping () -> Content
    ) -> some View { rotor(systemRotor.name, "", entries) }
    nonisolated public func accessibilityRotor<Content: AccessibilityRotorContent>(
        _ labelKey: LocalizedStringKey, @AccessibilityRotorContentBuilder entries: @escaping () -> Content
    ) -> some View { rotor(nil, Text(labelKey).rawString, entries) }
    @_disfavoredOverload
    nonisolated public func accessibilityRotor<Content: AccessibilityRotorContent>(
        _ label: LocalizedStringResource, @AccessibilityRotorContentBuilder entries: @escaping () -> Content
    ) -> some View { rotor(nil, Text(label).rawString, entries) }
    @_disfavoredOverload
    nonisolated public func accessibilityRotor<L: StringProtocol, Content: AccessibilityRotorContent>(
        _ label: L, @AccessibilityRotorContentBuilder entries: @escaping () -> Content
    ) -> some View { rotor(nil, String(label), entries) }

    // MARK: The entries of a collection

    nonisolated public func accessibilityRotor<EntryModel: Identifiable>(
        _ rotorLabel: Text, entries: [EntryModel], entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(nil, rotorLabel.rawString, entries, \.id, entryLabel) }
    nonisolated public func accessibilityRotor<EntryModel, ID: Hashable>(
        _ rotorLabel: Text, entries: [EntryModel], entryID: KeyPath<EntryModel, ID>, entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(nil, rotorLabel.rawString, entries, entryID, entryLabel) }
    nonisolated public func accessibilityRotor<EntryModel: Identifiable>(
        _ systemRotor: AccessibilitySystemRotor, entries: [EntryModel], entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(systemRotor.name, "", entries, \.id, entryLabel) }
    nonisolated public func accessibilityRotor<EntryModel, ID: Hashable>(
        _ systemRotor: AccessibilitySystemRotor, entries: [EntryModel], entryID: KeyPath<EntryModel, ID>,
        entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(systemRotor.name, "", entries, entryID, entryLabel) }
    nonisolated public func accessibilityRotor<EntryModel: Identifiable>(
        _ rotorLabelKey: LocalizedStringKey, entries: [EntryModel], entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(nil, Text(rotorLabelKey).rawString, entries, \.id, entryLabel) }
    nonisolated public func accessibilityRotor<EntryModel, ID: Hashable>(
        _ rotorLabelKey: LocalizedStringKey, entries: [EntryModel], entryID: KeyPath<EntryModel, ID>,
        entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(nil, Text(rotorLabelKey).rawString, entries, entryID, entryLabel) }
    @_disfavoredOverload
    nonisolated public func accessibilityRotor<L: StringProtocol, EntryModel: Identifiable>(
        _ rotorLabel: L, entries: [EntryModel], entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(nil, String(rotorLabel), entries, \.id, entryLabel) }
    @_disfavoredOverload
    nonisolated public func accessibilityRotor<L: StringProtocol, EntryModel, ID: Hashable>(
        _ rotorLabel: L, entries: [EntryModel], entryID: KeyPath<EntryModel, ID>, entryLabel: KeyPath<EntryModel, String>
    ) -> some View { rotor(nil, String(rotorLabel), entries, entryID, entryLabel) }

    // MARK: Parts of the text

    nonisolated public func accessibilityRotor(_ label: Text, textRanges: [Range<String.Index>]) -> some View {
        rotor(nil, label.rawString, textRanges)
    }
    nonisolated public func accessibilityRotor(
        _ systemRotor: AccessibilitySystemRotor, textRanges: [Range<String.Index>]
    ) -> some View { rotor(systemRotor.name, "", textRanges) }
    nonisolated public func accessibilityRotor(_ labelKey: LocalizedStringKey, textRanges: [Range<String.Index>]) -> some View {
        rotor(nil, Text(labelKey).rawString, textRanges)
    }
    @_disfavoredOverload
    nonisolated public func accessibilityRotor<L: StringProtocol>(_ label: L, textRanges: [Range<String.Index>]) -> some View {
        rotor(nil, String(label), textRanges)
    }

    /// Lets rotors that use the same namespace go to the view (`SwiftUI.View.accessibilityRotorEntry(id:in:)`).
    nonisolated public func accessibilityRotorEntry<ID: Hashable>(id: ID, in namespace: Namespace.ID) -> some View {
        _accessibility { $0.links = [.rotorEntry(_NamespacedID(id, in: namespace))] }
    }
}

// MARK: - Focus

/// Where assistive technologies are (`SwiftUI.AccessibilityFocusState`).
@propertyWrapper
public struct AccessibilityFocusState<Value: Hashable>: DynamicProperty {
    @propertyWrapper public struct Binding {
        let state: FocusState<Value>.Binding

        public var wrappedValue: Value {
            get { state.wrappedValue }
            nonmutating set { state.wrappedValue = newValue }
        }

        public var projectedValue: Binding { self }
    }

    private var state: FocusState<Value>

    public init() where Value == Bool { state = FocusState() }
    public init<T: Hashable>() where Value == T? { state = FocusState() }

    /// The Mac does not say which of the technologies moved the focus.
    public init(for technologies: AccessibilityTechnologies) where Value == Bool { self.init() }
    public init<T: Hashable>(for technologies: AccessibilityTechnologies) where Value == T? { self.init() }

    public var wrappedValue: Value {
        get { state.wrappedValue }
        nonmutating set { state.wrappedValue = newValue }
    }

    public var projectedValue: Binding { Binding(state: state.projectedValue) }
}

nonisolated extension View {
    nonisolated private func accessibilityFocus(get: @escaping () -> Bool, set: @escaping (Bool) -> Void) -> _AccessibleView<Self> {
        var modifier = AccessibilityAttachmentModifier()
        modifier.focus = _AccessibilityFocus(get: get, set: set)
        return self.modifier(modifier)
    }

    /// Ties `condition` to whether assistive technologies are on the view (`SwiftUI.View.accessibilityFocused(_:)`).
    nonisolated public func accessibilityFocused(
        _ condition: AccessibilityFocusState<Bool>.Binding
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityFocus(get: { condition.wrappedValue }, set: { condition.wrappedValue = $0 })
    }

    /// The same when the view is one of several, each with its value.
    nonisolated public func accessibilityFocused<Value: Hashable>(
        _ binding: AccessibilityFocusState<Value?>.Binding, equals value: Value
    ) -> ModifiedContent<Self, AccessibilityAttachmentModifier> {
        accessibilityFocus(get: { binding.wrappedValue == value }, set: { isFocused in
            if isFocused {
                binding.wrappedValue = value
            } else if binding.wrappedValue == value {
                binding.wrappedValue = nil
            }
        })
    }
}
