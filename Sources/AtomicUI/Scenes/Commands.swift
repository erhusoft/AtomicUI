import AtomicCore

// MARK: - Commands Protocol

/// A type that represents a collection of menu commands for an application (`SwiftUI.Commands`).
public protocol Commands {
    associatedtype Body: Commands

    @CommandsBuilder var body: Self.Body { get }
}

// MARK: - EmptyCommands

/// An empty collection of commands (`SwiftUI.EmptyCommands`).
public struct EmptyCommands: Commands {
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
    public static let appTermination = CommandGroupPlacement(rawValue: "appTermination")
    public static let newItem = CommandGroupPlacement(rawValue: "newItem")
    public static let saveItem = CommandGroupPlacement(rawValue: "saveItem")
    public static let printItem = CommandGroupPlacement(rawValue: "printItem")
    public static let undoRedo = CommandGroupPlacement(rawValue: "undoRedo")
    public static let pasteboard = CommandGroupPlacement(rawValue: "pasteboard")
    public static let windowArrangement = CommandGroupPlacement(rawValue: "windowArrangement")
    public static let help = CommandGroupPlacement(rawValue: "help")
}

// MARK: - CommandGroup

/// A group of commands inserted at a specific menu location (`SwiftUI.CommandGroup`).
public struct CommandGroup<Content: View>: Commands {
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
public struct CommandMenu<Content: View>: Commands {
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
public struct SidebarCommands: Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for managing inspector visibility (`SwiftUI.InspectorCommands`).
public struct InspectorCommands: Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for managing toolbar visibility (`SwiftUI.ToolbarCommands`).
public struct ToolbarCommands: Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for editing text (`SwiftUI.TextEditingCommands`).
public struct TextEditingCommands: Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for formatting text (`SwiftUI.TextFormattingCommands`).
public struct TextFormattingCommands: Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

/// Standard commands for importing assets from devices (`SwiftUI.ImportFromDevicesCommands`).
public struct ImportFromDevicesCommands: Commands {
    public init() {}
    public var body: EmptyCommands { EmptyCommands() }
}

// MARK: - Tuple & Compound Commands

public struct _TupleCommands<C0: Commands, C1: Commands>: Commands {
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

public struct _ConditionalCommands<TrueC: Commands, FalseC: Commands>: Commands {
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

// MARK: - Scene Extension

extension Scene {
    /// Adds commands to the scene (`SwiftUI.Scene.commands`).
    public func commands<C: Commands>(@CommandsBuilder content: () -> C) -> some Scene {
        self
    }
}
