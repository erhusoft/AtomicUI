@_spi(Host) import AtomicCore
import AtomicKit

// MARK: - Commands Protocol

/// A type that represents a collection of menu commands for an application (`SwiftUI.Commands`).
@MainActor @preconcurrency public protocol Commands {
    associatedtype Body: Commands

    @CommandsBuilder @MainActor @preconcurrency var body: Self.Body { get }
}

// MARK: - EmptyCommands

/// An empty collection of commands (`SwiftUI.EmptyCommands`).
public struct EmptyCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}

    public var body: EmptyCommands { self }
}

// MARK: - CommandGroupPlacement

/// A location within a menu where command items can be placed (`SwiftUI.CommandGroupPlacement`).
public struct CommandGroupPlacement: Sendable, Equatable, Hashable {
    public let rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public static let appInfo = CommandGroupPlacement(rawValue: "appInfo")
    public static let appSettings = CommandGroupPlacement(rawValue: "appSettings")
    public static let systemServices = CommandGroupPlacement(rawValue: "systemServices")
    public static let appVisibility = CommandGroupPlacement(rawValue: "appVisibility")
    public static let appTermination = CommandGroupPlacement(rawValue: "appTermination")
    public static let newItem = CommandGroupPlacement(rawValue: "newItem")
    public static let saveItem = CommandGroupPlacement(rawValue: "saveItem")
    public static let importExport = CommandGroupPlacement(rawValue: "importExport")
    public static let printItem = CommandGroupPlacement(rawValue: "printItem")
    public static let undoRedo = CommandGroupPlacement(rawValue: "undoRedo")
    public static let pasteboard = CommandGroupPlacement(rawValue: "pasteboard")
    public static let textEditing = CommandGroupPlacement(rawValue: "textEditing")
    public static let textFormatting = CommandGroupPlacement(rawValue: "textFormatting")
    public static let toolbar = CommandGroupPlacement(rawValue: "toolbar")
    public static let sidebar = CommandGroupPlacement(rawValue: "sidebar")
    public static let windowSize = CommandGroupPlacement(rawValue: "windowSize")
    public static let singleWindowList = CommandGroupPlacement(rawValue: "singleWindowList")
    public static let windowList = CommandGroupPlacement(rawValue: "windowList")
    public static let windowArrangement = CommandGroupPlacement(rawValue: "windowArrangement")
    public static let help = CommandGroupPlacement(rawValue: "help")
}

// MARK: - CommandGroup

/// A group of commands inserted at a specific menu location (`SwiftUI.CommandGroup`).
public struct CommandGroup<Content: View>: _RemoveGlobalActorIsolation, Commands {
    public enum Behavior: Sendable, Equatable, Hashable {
        case replacing
        case addingBefore
        case addingAfter
    }

    public let placement: CommandGroupPlacement
    public let behavior: Behavior
    public let content: Content

    public init(replacing placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.behavior = .replacing
        self.content = addition()
    }

    public init(before placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.behavior = .addingBefore
        self.content = addition()
    }

    public init(after placement: CommandGroupPlacement, @ViewBuilder addition: () -> Content) {
        self.placement = placement
        self.behavior = .addingAfter
        self.content = addition()
    }

    public var body: EmptyCommands {
        EmptyCommands()
    }
}

// MARK: - CommandMenu

/// A top-level menu containing commands (`SwiftUI.CommandMenu`).
public struct CommandMenu<Content: View>: _RemoveGlobalActorIsolation, Commands {
    public let name: Text
    public let content: Content

    public init(_ titleKey: LocalizedStringKey, @ViewBuilder content: () -> Content) {
        self.name = Text(titleKey)
        self.content = content()
    }

    public init<S: StringProtocol>(_ title: S, @ViewBuilder content: () -> Content) {
        self.name = Text(title)
        self.content = content()
    }

    public var body: EmptyCommands {
        EmptyCommands()
    }
}

// MARK: - Built-in Standard Commands

/// Standard commands for managing sidebar visibility (`SwiftUI.SidebarCommands`).
public struct SidebarCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for managing inspector visibility (`SwiftUI.InspectorCommands`).
public struct InspectorCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for managing toolbar visibility (`SwiftUI.ToolbarCommands`).
public struct ToolbarCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for editing text (`SwiftUI.TextEditingCommands`).
public struct TextEditingCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for formatting text (`SwiftUI.TextFormattingCommands`).
public struct TextFormattingCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for importing assets from devices (`SwiftUI.ImportFromDevicesCommands`).
public struct ImportFromDevicesCommands: _RemoveGlobalActorIsolation, Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

// MARK: - Tuple & Compound Commands

public struct _TupleCommands<C0: Commands, C1: Commands>: _RemoveGlobalActorIsolation, Commands {
    public let c0: C0
    public let c1: C1

    public init(_ c0: C0, _ c1: C1) {
        self.c0 = c0
        self.c1 = c1
    }

    public var body: EmptyCommands { EmptyCommands() }
}

// MARK: - CommandsBuilder

/// A result builder that constructs command hierarchies (`SwiftUI.CommandsBuilder`).
@resultBuilder
public struct CommandsBuilder {
    public static func buildBlock() -> EmptyCommands {
        EmptyCommands()
    }

    public static func buildBlock<C: Commands>(_ command: C) -> C {
        command
    }

    public static func buildBlock<C0: Commands, C1: Commands>(_ c0: C0, _ c1: C1) -> _TupleCommands<C0, C1> {
        _TupleCommands(c0, c1)
    }

    public static func buildPartialBlock<C: Commands>(first: C) -> C {
        first
    }

    public static func buildPartialBlock<C0: Commands, C1: Commands>(accumulated: C0, next: C1) -> _TupleCommands<C0, C1> {
        _TupleCommands(accumulated, next)
    }

    public static func buildOptional<C: Commands>(_ component: C?) -> C? {
        component
    }

    public static func buildEither<TrueC: Commands, FalseC: Commands>(first component: TrueC) -> _ConditionalCommands<TrueC, FalseC> {
        _ConditionalCommands(storage: .first(component))
    }

    public static func buildEither<TrueC: Commands, FalseC: Commands>(second component: FalseC) -> _ConditionalCommands<TrueC, FalseC> {
        _ConditionalCommands(storage: .second(component))
    }
}

public struct _ConditionalCommands<TrueC: Commands, FalseC: Commands>: _RemoveGlobalActorIsolation, Commands {
    public enum Storage {
        case first(TrueC)
        case second(FalseC)
    }

    public let storage: Storage

    public init(storage: Storage) {
        self.storage = storage
    }

    public var body: EmptyCommands { EmptyCommands() }
}

extension Optional: Commands where Wrapped: Commands {
    public var body: EmptyCommands { EmptyCommands() }
}

// MARK: - Internal Pipeline Types

/// Inputs passed to commands evaluation (`SwiftUI._CommandsInputs`).
public struct _CommandsInputs: Sendable {
    public init() {}
}

/// Outputs collected during commands evaluation (`SwiftUI._CommandsOutputs`).
public struct _CommandsOutputs: @unchecked Sendable {
    private var items: [Any] = []

    public init() {}

    public var isEmpty: Bool { items.isEmpty }
    public var count: Int { items.count }

    public mutating func append<C: Commands>(_ command: C) {
        items.append(command)
    }
}

/// Resolved commands representation (`SwiftUI._ResolvedCommands`).
public struct _ResolvedCommands: Sendable {
    public init() {}
}

// MARK: - Resolution

/// The commands of an app, laid flat: what goes into the standard menus, and the menus of its own.
struct _CommandList {
    struct Group {
        let placement: CommandGroupPlacement
        let isReplacement: Bool
        let goesBefore: Bool
        let content: AnyView
    }

    struct Menu {
        let name: String
        let content: AnyView
    }

    /// Adds what `other` has, as if it were read here.
    mutating func append(_ other: _CommandList) {
        groups += other.groups
        menus += other.menus
        standard.formUnion(other.standard)
    }

    var groups: [Group] = []
    var menus: [Menu] = []
    /// The groups of commands that come made.
    var standard: Set<_StandardCommands> = []
}

/// The commands that an app asks for by name.
enum _StandardCommands { case sidebar, inspector, toolbar, textEditing, textFormatting, importFromDevices }

private protocol _NamedCommands: _PrimitiveCommands { static var name: _StandardCommands { get } }

extension _NamedCommands {
    @MainActor func _resolve(into list: inout _CommandList) { list.standard.insert(Self.name) }
}

extension SidebarCommands: _NamedCommands { fileprivate static var name: _StandardCommands { .sidebar } }
extension InspectorCommands: _NamedCommands { fileprivate static var name: _StandardCommands { .inspector } }
extension ToolbarCommands: _NamedCommands { fileprivate static var name: _StandardCommands { .toolbar } }
extension TextEditingCommands: _NamedCommands { fileprivate static var name: _StandardCommands { .textEditing } }
extension TextFormattingCommands: _NamedCommands { fileprivate static var name: _StandardCommands { .textFormatting } }
extension ImportFromDevicesCommands: _NamedCommands { fileprivate static var name: _StandardCommands { .importFromDevices } }

/// Commands that add themselves to the list instead of being read through their body.
protocol _PrimitiveCommands {
    @MainActor func _resolve(into list: inout _CommandList)
}

nonisolated extension Commands {
    @MainActor func _resolveCommands(into list: inout _CommandList) {
        if let primitive = self as? any _PrimitiveCommands {
            primitive._resolve(into: &list)
        } else {
            _connected(self).body._resolveCommands(into: &list)
        }
    }
}

extension EmptyCommands: _PrimitiveCommands {
    @MainActor func _resolve(into list: inout _CommandList) {}
}

extension CommandGroup: _PrimitiveCommands {
    @MainActor func _resolve(into list: inout _CommandList) {
        list.groups.append(.init(placement: placement, isReplacement: behavior == .replacing,
                                 goesBefore: behavior == .addingBefore, content: AnyView(content)))
    }
}

extension CommandMenu: _PrimitiveCommands {
    @MainActor func _resolve(into list: inout _CommandList) {
        list.menus.append(.init(name: name.plainString, content: AnyView(content)))
    }
}

extension _TupleCommands: _PrimitiveCommands {
    @MainActor func _resolve(into list: inout _CommandList) {
        c0._resolveCommands(into: &list)
        c1._resolveCommands(into: &list)
    }
}

extension _ConditionalCommands: _PrimitiveCommands {
    @MainActor func _resolve(into list: inout _CommandList) {
        switch storage {
        case .first(let commands): commands._resolveCommands(into: &list)
        case .second(let commands): commands._resolveCommands(into: &list)
        }
    }
}

extension Optional: _PrimitiveCommands where Wrapped: Commands {
    @MainActor func _resolve(into list: inout _CommandList) {
        self?._resolveCommands(into: &list)
    }
}

// MARK: - Scene Extension

/// A scene with commands. On macOS they go into the menu bar; the other platforms have none yet.
public struct _CommandsScene<Base: Scene, C: Commands>: Scene {
    let base: Base
    /// Whether it takes away the commands that the scene has.
    var removes = false
    let content: (() -> C)?

    public var body: Never {
        fatalError("_CommandsScene is a primitive scene")
    }
}

#if os(macOS) || os(Windows)
extension _CommandsScene: _SceneInternal {
    @MainActor @preconcurrency public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        #if os(macOS)
        if let content { _MainMenu.shared.add { content()._resolveCommands(into: &$0) } }
        #elseif os(Windows)
        if let content { _WindowsCommandRegistry.shared.add { content()._resolveCommands(into: &$0) } }
        #endif
        return base._makeAndPresentNativeWindows()
    }
}
#endif

extension Scene {
    /// Adds commands to the scene (`SwiftUI.Scene.commands`).
    ///
    /// The content is read again whenever a menu is about to show or to look for a shortcut, so its titles and its
    /// disabled buttons follow the state of the app.
    public func commands<C: Commands>(@CommandsBuilder content: @escaping () -> C) -> some Scene {
        _CommandsScene(base: self, content: content)
    }

    /// Takes away the commands of the scene, those every scene has included (`SwiftUI.Scene.commandsRemoved()`).
    public func commandsRemoved() -> some Scene {
        _CommandsScene<Self, EmptyCommands>(base: self, removes: true, content: nil)
    }

    /// Puts other commands in place of those of the scene (`SwiftUI.Scene.commandsReplaced(content:)`).
    public func commandsReplaced<C: Commands>(@CommandsBuilder content: @escaping () -> C) -> some Scene {
        _CommandsScene(base: self, removes: true, content: content)
    }
}
