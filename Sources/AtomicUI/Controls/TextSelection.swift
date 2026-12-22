import Foundation
import AtomicCore

/// What is selected in a text, or where its cursor is (`SwiftUI.TextSelection`).
public struct TextSelection: Equatable, Hashable, Sendable {
    /// The selected ranges of a text (`SwiftUI.TextSelection.Indices`).
    public enum Indices: Equatable, Hashable, Sendable {
        case selection(Range<String.Index>)
        case multiSelection(RangeSet<String.Index>)

        public func hash(into hasher: inout Hasher) {
            switch self {
            case .selection(let range): hasher.combine(range)
            case .multiSelection(let set): for range in set.ranges { hasher.combine(range) }
            }
        }
    }

    public let indices: Indices
    /// Which side the cursor belongs to where a line breaks.
    public var affinity: TextSelectionAffinity = .automatic

    public init(range: Range<String.Index>) { indices = .selection(range) }

    public init(ranges: RangeSet<String.Index>) { indices = .multiSelection(ranges) }

    public init(insertionPoint: String.Index) { self.init(range: insertionPoint..<insertionPoint) }

    /// Whether it is only a cursor.
    public var isInsertion: Bool {
        switch indices {
        case .selection(let range): range.isEmpty
        case .multiSelection(let set): set.isEmpty
        }
    }

    init(_ selection: _TextSelection, in text: String) {
        func index(_ offset: Int) -> String.Index {
            text.index(text.startIndex, offsetBy: offset, limitedBy: text.endIndex) ?? text.endIndex
        }
        self.init(range: index(selection.range.lowerBound)..<index(selection.range.upperBound))
    }

    /// The characters it covers in `text`, from the first to the last one.
    func offsets(in text: String) -> _TextSelection {
        let range: Range<String.Index> = switch indices {
        case .selection(let range): range
        case .multiSelection(let set):
            set.ranges.first.map { $0.lowerBound..<(set.ranges.last ?? $0).upperBound } ?? text.endIndex..<text.endIndex
        }
        // An index of a longer text that was there before stops at the end of this one.
        func offset(_ index: String.Index) -> Int { text.distance(from: text.startIndex, to: min(index, text.endIndex)) }
        return _TextSelection(anchor: offset(range.lowerBound), head: offset(range.upperBound))
    }
}

/// What is selected in a text with attributes, or where its cursor is (`SwiftUI.AttributedTextSelection`).
public struct AttributedTextSelection: Equatable, Hashable, Sendable {
    /// Where it is in a text (`SwiftUI.AttributedTextSelection.Indices`).
    public enum Indices: Equatable, Sendable {
        case insertionPoint(AttributedString.Index)
        case ranges(RangeSet<AttributedString.Index>)
    }

    private var chosen: Indices?
    private var typing: AttributeContainer?

    /// The cursor at the end of the text.
    public init() {}

    public init(insertionPoint: AttributedString.Index, typingAttributes: AttributeContainer? = nil) {
        chosen = .insertionPoint(insertionPoint)
        typing = typingAttributes
    }

    public init(range: Range<AttributedString.Index>) {
        chosen = range.isEmpty ? .insertionPoint(range.lowerBound) : .ranges(RangeSet(range))
    }

    public init(ranges: RangeSet<AttributedString.Index>) { chosen = .ranges(ranges) }

    public func indices(in text: AttributedString) -> Indices { chosen ?? .insertionPoint(text.endIndex) }

    /// The attributes that text typed now would get.
    public func typingAttributes(in text: AttributedString) -> AttributeContainer {
        if let typing { return typing }
        let characters = text.characters
        let start: AttributedString.Index = switch indices(in: text) {
        case .insertionPoint(let index): index > text.startIndex ? characters.index(before: min(index, text.endIndex)) : index
        case .ranges(let set): set.ranges.first?.lowerBound ?? text.startIndex
        }
        guard start < text.endIndex else { return AttributeContainer() }
        return text.runs[start].attributes
    }

    public func hash(into hasher: inout Hasher) {
        // The places of a text with attributes have no hash of their own.
        switch chosen {
        case nil: hasher.combine(0)
        case .insertionPoint: hasher.combine(1)
        case .ranges(let set): hasher.combine(2 + set.ranges.count)
        }
    }

    init(_ selection: _TextSelection, in text: AttributedString) {
        let characters = text.characters
        func index(_ offset: Int) -> AttributedString.Index {
            characters.index(characters.startIndex, offsetBy: offset, limitedBy: characters.endIndex) ?? characters.endIndex
        }
        self.init(range: index(selection.range.lowerBound)..<index(selection.range.upperBound))
    }

    func offsets(in text: AttributedString) -> _TextSelection {
        let characters = text.characters
        func offset(_ index: AttributedString.Index) -> Int {
            characters.distance(from: characters.startIndex, to: min(index, characters.endIndex))
        }
        switch indices(in: text) {
        case .insertionPoint(let index): return _TextSelection(anchor: offset(index), head: offset(index))
        case .ranges(let set):
            guard let first = set.ranges.first, let last = set.ranges.last else {
                return _TextSelection(anchor: characters.count, head: characters.count)
            }
            return _TextSelection(anchor: offset(first.lowerBound), head: offset(last.upperBound))
        }
    }
}
