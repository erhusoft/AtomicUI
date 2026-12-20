import Foundation
import AtomicCore

// MARK: - Default Label Views

/// The default label used for a button (`SwiftUI.DefaultButtonLabel`).
public struct DefaultButtonLabel: View {
    public init() {}
    public var body: some View {
        Text("Button")
    }
}

/// The default label used for a date progress view (`SwiftUI.DefaultDateProgressLabel`).
public struct DefaultDateProgressLabel: View {
    public init() {}
    public var body: some View {
        Text("Date Progress")
    }
}

/// The default label for settings link navigation (`SwiftUI.DefaultSettingsLinkLabel`).
public struct DefaultSettingsLinkLabel: View {
    public init() {}
    public var body: some View {
        Label("Settings...", systemImage: "gear")
    }
}

/// The default label for share link items (`SwiftUI.DefaultShareLinkLabel`).
public struct DefaultShareLinkLabel: View {
    public init() {}
    public var body: some View {
        Label("Share...", systemImage: "square.and.arrow.up")
    }
}

/// The default label for tab items (`SwiftUI.DefaultTabLabel`).
public struct DefaultTabLabel: View {
    public init() {}
    public var body: some View {
        Text("Tab")
    }
}

/// The default label for a window visibility toggle (`SwiftUI.DefaultWindowVisibilityToggleLabel`).
public struct DefaultWindowVisibilityToggleLabel: View {
    public init() {}
    public var body: some View {
        Text("Toggle Window")
    }
}

// MARK: - Placements & Severity

/// Placement of a container background (`SwiftUI.ContainerBackgroundPlacement`).
public struct ContainerBackgroundPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Placement options for content margins (`SwiftUI.ContentMarginPlacement`).
public struct ContentMarginPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Placement options for content toolbars (`SwiftUI.ContentToolbarPlacement`).
public struct ContentToolbarPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Placement options for search fields (`SwiftUI.SearchFieldPlacement`).
public struct SearchFieldPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Placement options for search suggestions (`SwiftUI.SearchSuggestionsPlacement`).
public struct SearchSuggestionsPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Placement options for text input formatting controls (`SwiftUI.TextInputFormattingControlPlacement`).
public struct TextInputFormattingControlPlacement: Sendable, Equatable, Hashable {
    public init() {}
}

/// Severity classification for dialog presentations (`SwiftUI.DialogSeverity`).
public struct DialogSeverity: Sendable, Equatable, Hashable {
    public init() {}
}

// MARK: - Toolbar Default Item

/// An internal kind indicator for default toolbar items (`SwiftUI.ToolbarDefaultItemKind`).
public struct ToolbarDefaultItemKind: Sendable, Equatable, Hashable {
    public init() {}
}

/// A default item in a toolbar (`SwiftUI.DefaultToolbarItem`).
public struct DefaultToolbarItem: Sendable {
    public init() {}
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
public struct _DigitalCrownModifier: ViewModifier, Sendable {
    public init() {}
    public func body(content: Content) -> some View {
        content
    }
}

/// An internal modifier for default focus behavior (`SwiftUI._DefaultFocusModifier`).
public struct _DefaultFocusModifier: ViewModifier, Sendable {
    public init() {}
    public func body(content: Content) -> some View {
        content.focusable(true)
    }
}
