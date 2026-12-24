import Foundation
@_spi(Host) import AtomicCore

/// What finds a view of a list when its first letters are typed.
struct _TypeSelectModifier: _RemoveGlobalActorIsolation, ViewModifier {
    /// `nil` when nothing typed finds the view.
    let text: Text?

    func body(content: Content) -> some View { content }
}

nonisolated extension View {
    /// The text that, typed with the keyboard in a list or a table, chooses the row of this view. Without one, nothing
    /// typed chooses it (`SwiftUI.View.typeSelectEquivalent(_:)`).
    nonisolated public func typeSelectEquivalent(_ text: Text?) -> some View {
        modifier(_TypeSelectModifier(text: text))
    }

    /// (`SwiftUI.View.typeSelectEquivalent(_:)`)
    nonisolated public func typeSelectEquivalent(_ stringKey: LocalizedStringKey) -> some View {
        typeSelectEquivalent(Text(stringKey))
    }

    /// (`SwiftUI.View.typeSelectEquivalent(_:)`)
    @_disfavoredOverload
    nonisolated public func typeSelectEquivalent(_ stringResource: LocalizedStringResource) -> some View {
        typeSelectEquivalent(Text(stringResource))
    }

    /// (`SwiftUI.View.typeSelectEquivalent(_:)`)
    @_disfavoredOverload
    nonisolated public func typeSelectEquivalent<S: StringProtocol>(_ string: S) -> some View {
        typeSelectEquivalent(Text(string))
    }
}

/// The text a view is found by: the one it says, or else the first one written in it. A view of the app is looked into
/// unless it keeps or reads something, which it cannot do outside the screen.
@MainActor func typeSelectText(of view: Any) -> String? {
    var pending: [Any] = [view]
    var steps = 0
    while let value = pending.popLast() {
        steps += 1
        if steps > 300 { return nil }
        if let text = value as? Text {
            let string = text.plainString
            if !string.isEmpty { return string }
            continue
        }
        if let modified = modifiedParts(of: value) {
            if let own = modified.modifier as? _TypeSelectModifier { return own.text?.plainString }
            pending.append(modified.content)
            continue
        }
        if let several = value as? any _ViewSequence {
            pending.append(contentsOf: several._sequence().reversed().map(\.view))
            continue
        }
        let mirror = Mirror(reflecting: value)
        if mirror.displayStyle == .optional {
            if let wrapped = mirror.children.first?.value { pending.append(wrapped) }
            continue
        }
        if let any = value as? AnyView {
            pending.append(any._content)
            continue
        }
        // The name of an image is not written.
        guard let view = value as? any View, !(view is Image) else { continue }
        let children = mirror.children.map(\.value)
        let inside = children.filter { $0 is any View }
        if !inside.isEmpty {
            pending.append(contentsOf: inside.reversed())
        } else if hasBody(view), !children.contains(where: { $0 is any DynamicProperty }) {
            pending.append(view.body)
        }
    }
    return nil
}

private func hasBody<V: View>(_ view: V) -> Bool { V.Body.self != Never.self }

/// The rows whose text starts with what is typed.
final class _TypedRows {
    private var typed = ""
    private var last = Date.distantPast

    /// The place of the row for one more letter, after `current` or in it if the letter goes on with the ones before.
    func find(_ characters: String, from current: Int?, count: Int, title: (Int) -> String?, now: Date = Date()) -> Int? {
        if now.timeIntervalSince(last) > 1 { typed = "" }
        // A space only goes on with what was being typed.
        if typed.isEmpty, characters.allSatisfy(\.isWhitespace) { return nil }
        let isFirst = typed.isEmpty
        typed += characters
        last = now
        guard count > 0 else { return nil }
        let start = current.map { isFirst ? $0 + 1 : $0 } ?? 0
        for offset in 0..<count {
            let index = (start + offset) % count
            if let title = title(index),
               title.range(of: typed, options: [.caseInsensitive, .diacriticInsensitive, .anchored]) != nil { return index }
        }
        return nil
    }
}
