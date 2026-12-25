// What the systems of Apple give and the others do not. Nothing here is compiled for them.
#if !canImport(Darwin)
import Foundation

extension String.StandardComparator {
    /// Foundation has here no comparison that follows the language, so texts are compared by their characters.
    public static var localizedStandard: String.StandardComparator { .lexical }
}

/// The value written in a text. A formatter of another class than these cannot be asked for it.
func _object(_ formatter: Formatter, _ text: String) -> Any? {
    switch formatter {
    case let number as NumberFormatter: number.number(from: text)
    case let date as DateFormatter: date.date(from: text)
    case let date as ISO8601DateFormatter: date.date(from: text)
    default: nil
    }
}

/// Undoes changes, and does them again (`Foundation.UndoManager`).
///
/// What is registered in the same event is undone together.
@MainActor public final class UndoManager {
    private struct Change {
        weak var target: AnyObject?
        let undo: @MainActor () -> Void
    }
    private struct Group {
        var changes: [Change] = []
        var name = ""
    }
    private var undos: [Group] = [], redos: [Group] = []
    /// The one that is being filled.
    private var open: Group?

    public private(set) var isUndoing = false
    public private(set) var isRedoing = false
    /// How many groups are kept, or 0 for all of them.
    public var levelsOfUndo = 0

    public init() {}

    public var canUndo: Bool { open != nil || !undos.isEmpty }
    public var canRedo: Bool { !redos.isEmpty }
    public var undoActionName: String { (open ?? undos.last)?.name ?? "" }
    public var redoActionName: String { redos.last?.name ?? "" }

    public func registerUndo<Target: AnyObject>(withTarget target: Target, handler: @escaping @MainActor (Target) -> Void) {
        let change = Change(target: target) { [weak target] in if let target { handler(target) } }
        if !isUndoing && !isRedoing { redos = [] }
        if open == nil {
            open = Group()
            if !isUndoing && !isRedoing {
                DispatchQueue.main.async { [weak self] in MainActor.assumeIsolated { self?.close() } }
            }
        }
        open?.changes.append(change)
    }

    public func setActionName(_ name: String) {
        if open != nil { open?.name = name } else if !undos.isEmpty { undos[undos.count - 1].name = name }
    }

    public func undo() {
        close()
        guard let group = undos.popLast() else { return }
        isUndoing = true
        redos += again(group)
        isUndoing = false
    }

    public func redo() {
        close()
        guard let group = redos.popLast() else { return }
        isRedoing = true
        undos += again(group)
        isRedoing = false
    }

    public func removeAllActions() {
        undos = []
        redos = []
        open = nil
    }

    public func removeAllActions(withTarget target: Any) {
        let target = target as AnyObject
        func left(_ group: Group) -> Group? {
            var group = group
            group.changes.removeAll { $0.target == nil || $0.target === target }
            return group.changes.isEmpty ? nil : group
        }
        undos = undos.compactMap(left)
        redos = redos.compactMap(left)
        open = open.flatMap(left)
    }

    /// Undoes a group, and gives what does it again.
    private func again(_ group: Group) -> [Group] {
        group.changes.reversed().forEach { $0.undo() }
        var made = open
        open = nil
        if made?.name.isEmpty == true { made?.name = group.name }
        return made.map { [$0] } ?? []
    }

    private func close() {
        guard let group = open else { return }
        open = nil
        undos.append(group)
        if levelsOfUndo > 0, undos.count > levelsOfUndo { undos.removeFirst(undos.count - levelsOfUndo) }
    }
}
#endif
