import Foundation
import AtomicCore

// MARK: - Default Label Views

/// The default label used for a button (`SwiftUI.DefaultButtonLabel`).
public struct DefaultButtonLabel: _RemoveGlobalActorIsolation, View {
    public init() {}
    public var body: some View {
        Text("Button")
    }
}

/// The default label used for a date progress view (`SwiftUI.DefaultDateProgressLabel`).
public struct DefaultDateProgressLabel: _RemoveGlobalActorIsolation, View {
    private var timerInterval: ClosedRange<Date>
    private var countsDown: Bool

    init(timerInterval: ClosedRange<Date>, countsDown: Bool) {
        self.timerInterval = timerInterval
        self.countsDown = countsDown
    }

    public init() {
        let now = Date()
        self.init(timerInterval: now...now, countsDown: true)
    }

    public var body: some View {
        Text(timerInterval: timerInterval, countsDown: countsDown)
    }
}

/// The default label for settings link navigation (`SwiftUI.DefaultSettingsLinkLabel`).
public struct DefaultSettingsLinkLabel: _RemoveGlobalActorIsolation, View {
    public init() {}
    public var body: some View {
        Label("Settings\u{2026}", systemImage: "gear")
    }
}

/// The default label for share link items (`SwiftUI.DefaultShareLinkLabel`).
public struct DefaultShareLinkLabel: _RemoveGlobalActorIsolation, View {
    private var title = Text("Share\u{2026}")

    public init() {}
    init(_ titleKey: LocalizedStringKey) { title = Text(titleKey) }
    init<S: StringProtocol>(_ title: S) { self.title = Text(title) }
    init(_ title: Text) { self.title = title }

    public var body: some View {
        Label { title } icon: { Image(systemName: "square.and.arrow.up") }
    }
}

/// The default label for tab items (`SwiftUI.DefaultTabLabel`).
public struct DefaultTabLabel: _RemoveGlobalActorIsolation, View {
    private var label: AnyView?

    init(_ title: Text, _ image: Image) { label = AnyView(Label { title } icon: { image }) }

    public init() {}
    public var body: some View {
        if let label { label } else { Text("Tab") }
    }
}

/// The default label for a window visibility toggle (`SwiftUI.DefaultWindowVisibilityToggleLabel`).
public struct DefaultWindowVisibilityToggleLabel: _RemoveGlobalActorIsolation, View {
    let title: String

    public var body: some View { Text(verbatim: title) }
}

// MARK: - Placements & Severity

/// Placement of a container background (`SwiftUI.ContainerBackgroundPlacement`).
public struct ContainerBackgroundPlacement: Sendable, Equatable, Hashable {
    /// Behind all that is in the window.
    public static let window = ContainerBackgroundPlacement()
}

/// Placement options for content margins (`SwiftUI.ContentMarginPlacement`).
public struct ContentMarginPlacement: Sendable, Equatable, Hashable {
    private let rawValue: Int
    private init(rawValue: Int) { self.rawValue = rawValue }

    public init() { rawValue = 0 }

    public static let automatic = ContentMarginPlacement(rawValue: 0)
    public static let scrollContent = ContentMarginPlacement(rawValue: 1)
    public static let scrollIndicators = ContentMarginPlacement(rawValue: 2)
}

/// Placement options for content toolbars (`SwiftUI.ContentToolbarPlacement`).
public struct ContentToolbarPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Placement options for search fields (`SwiftUI.SearchFieldPlacement`).
public struct SearchFieldPlacement: Sendable, Equatable, Hashable {
    private let rawValue: Int

    private init(rawValue: Int) { self.rawValue = rawValue }
    public init() { rawValue = 0 }

    public static let automatic = SearchFieldPlacement(rawValue: 0)
    public static let toolbar = SearchFieldPlacement(rawValue: 1)
    public static let sidebar = SearchFieldPlacement(rawValue: 2)
    public static let toolbarPrincipal = SearchFieldPlacement(rawValue: 3)
}

/// Placement options for search suggestions (`SwiftUI.SearchSuggestionsPlacement`).
public struct SearchSuggestionsPlacement: Sendable, Equatable, Hashable {
    private let rawValue: Int

    /// Where the platform shows them: under the field on a Mac.
    public static let automatic = SearchSuggestionsPlacement(rawValue: 0)
    /// Under the field.
    public static let menu = SearchSuggestionsPlacement(rawValue: 1)
    /// In the content that is searched.
    public static let content = SearchSuggestionsPlacement(rawValue: 2)

    /// Some of the places (`SwiftUI.SearchSuggestionsPlacement.Set`).
    public struct Set: OptionSet, Sendable {
        public var rawValue: Int
        public init(rawValue: Int) { self.rawValue = rawValue }
        public static let menu = Set(rawValue: 1)
        public static let content = Set(rawValue: 2)
    }
}

/// Placement options for text input formatting controls (`SwiftUI.TextInputFormattingControlPlacement`).
public struct TextInputFormattingControlPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Severity classification for dialog presentations (`SwiftUI.DialogSeverity`).
public struct DialogSeverity: Sendable, Equatable, Hashable {
    private let rawValue: Int

    private init(rawValue: Int) { self.rawValue = rawValue }
    public init() { rawValue = 0 }

    public static let automatic = DialogSeverity(rawValue: 0)
    public static let critical = DialogSeverity(rawValue: 1)
    public static let standard = DialogSeverity(rawValue: 2)
}

// MARK: - Toolbar Default Item

/// An internal kind indicator for default toolbar items (`SwiftUI.ToolbarDefaultItemKind`).
public struct ToolbarDefaultItemKind: Sendable, Equatable, Hashable {
    private let rawValue: Int

    private init(rawValue: Int) { self.rawValue = rawValue }
    public init() { rawValue = 0 }

    public static let sidebarToggle = ToolbarDefaultItemKind(rawValue: 1)
    public static let title = ToolbarDefaultItemKind(rawValue: 2)
    public static let search = ToolbarDefaultItemKind(rawValue: 3)
}

/// An item the system puts in the toolbar, put somewhere else (`SwiftUI.DefaultToolbarItem`). The one of the search is
/// where it always is.
public struct DefaultToolbarItem: ToolbarContent {
    nonisolated let kind: ToolbarDefaultItemKind
    nonisolated let placement: ToolbarItemPlacement

    nonisolated public init(kind: ToolbarDefaultItemKind, placement: ToolbarItemPlacement = .automatic) {
        self.kind = kind
        self.placement = placement
    }

    public var body: Never { fatalError() }
    nonisolated public func _entries() -> [_ToolbarEntry]? { [] }
    nonisolated public func _entriesView() -> AnyView { AnyView(EmptyView()) }
}

// MARK: - Focus & Digital Crown

/// Priority evaluation for default focus items (`SwiftUI.DefaultFocusEvaluationPriority`).
public struct DefaultFocusEvaluationPriority: Sendable, Equatable, Hashable {
    private let rawValue: Int

    public init() {
        rawValue = 0
    }

    private init(rawValue: Int) {
        self.rawValue = rawValue
    }

    /// The default focus applies when the view appears with nothing focused.
    public static let automatic = DefaultFocusEvaluationPriority(rawValue: 0)
    /// Also when the user moves the focus into the scope; here it behaves as `automatic`.
    public static let userInitiated = DefaultFocusEvaluationPriority(rawValue: 1)
}

/// An event triggered by rotation of the digital crown (`SwiftUI.DigitalCrownEvent`).
public struct DigitalCrownEvent: Sendable, Equatable {
    public init() {}
}

/// An internal modifier that handles digital crown rotational inputs (`SwiftUI._DigitalCrownModifier`).
public struct _DigitalCrownModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public init() {}
    public func body(content: Content) -> some View {
        content
    }
}

/// An internal modifier for default focus behavior (`SwiftUI._DefaultFocusModifier`).
public struct _DefaultFocusModifier: _RemoveGlobalActorIsolation, ViewModifier, Sendable {
    public init() {}
    public func body(content: Content) -> some View {
        content.focusable(true)
    }
}
