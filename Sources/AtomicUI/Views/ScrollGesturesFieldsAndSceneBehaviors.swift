import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#elseif canImport(AtomicGraphics)
import AtomicGraphics
#endif
import AtomicCore

// MARK: - RenameAction and RenameButton
/// An action that triggers an inline rename operation (`SwiftUI.RenameAction`).
public struct RenameAction: Sendable {
    private let action: @Sendable () -> Void

    public init(action: @escaping @Sendable () -> Void = {}) {
        self.action = action
    }

    public func callAsFunction() {
        action()
    }
}

/// A button that triggers a rename action when pressed (`SwiftUI.RenameButton`).
public struct RenameButton: View {
    public init() {}

    public var body: some View {
        Button(action: {}) {
            Label("Rename", systemImage: "pencil")
        }
    }
}

// MARK: - ResetFocusAction
/// An action that resets focus to the default or target focus environment (`SwiftUI.ResetFocusAction`).
public struct ResetFocusAction: Sendable {
    private let action: @Sendable (String?) -> Void

    public init(action: @escaping @Sendable (String?) -> Void = { _ in }) {
        self.action = action
    }

    public func callAsFunction(in target: String? = nil) {
        action(target)
    }
}

// MARK: - RotateGesture and RotationGesture
/// A gesture that recognizes a rotation gesture (`SwiftUI.RotateGesture`).
public struct RotateGesture: _TrackpadGestureProviding {
    public typealias Value = Angle

    public var minimumAngleDelta: Angle

    public init(minimumAngleDelta: Angle = .zero) {
        self.minimumAngleDelta = minimumAngleDelta
    }

    public func _trackpad(changed: @escaping (Value) -> Void, ended: @escaping (Value) -> Void) -> _TrackpadSettings? {
        _TrackpadSettings(kind: .rotation, minimumDelta: abs(minimumAngleDelta.degrees),
                         changed: { changed(.degrees($0)) }, ended: { ended(.degrees($0)) })
    }

    public var body: Never {
        fatalError("RotateGesture cannot evaluate body directly")
    }
}

/// A gesture that recognizes rotation (`SwiftUI.RotationGesture`).
public struct RotationGesture: _TrackpadGestureProviding {
    public typealias Value = Angle

    public var minimumAngleDelta: Angle

    public init(minimumAngleDelta: Angle = .zero) {
        self.minimumAngleDelta = minimumAngleDelta
    }

    public func _trackpad(changed: @escaping (Value) -> Void, ended: @escaping (Value) -> Void) -> _TrackpadSettings? {
        _TrackpadSettings(kind: .rotation, minimumDelta: abs(minimumAngleDelta.degrees),
                         changed: { changed(.degrees($0)) }, ended: { ended(.degrees($0)) })
    }

    public var body: Never {
        fatalError("RotationGesture cannot evaluate body directly")
    }
}

// MARK: - RoundedBorderTextEditorStyle
/// A text editor style that displays a rounded border around the editor (`SwiftUI.RoundedBorderTextEditorStyle`).
public struct RoundedBorderTextEditorStyle: TextEditorStyle {
    public init() {}
}

// MARK: - Scene Behaviors and Padding
/// The launch behavior for a scene (`SwiftUI.SceneLaunchBehavior`).
public struct SceneLaunchBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let `default` = SceneLaunchBehavior(rawValue: 0)
    public static let deferred = SceneLaunchBehavior(rawValue: 1)
}

/// Insets representing standard scene padding (`SwiftUI.ScenePadding`).
public struct ScenePadding: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let minimum = ScenePadding(rawValue: 0)
    public static let standard = ScenePadding(rawValue: 1)
}

/// The restoration behavior of a scene's state (`SwiftUI.SceneRestorationBehavior`).
public struct SceneRestorationBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = SceneRestorationBehavior(rawValue: 0)
    public static let disabled = SceneRestorationBehavior(rawValue: 1)
}

// MARK: - Scroll Behaviors and Styles
/// The role of a scroll anchor point (`SwiftUI.ScrollAnchorRole`).
public struct ScrollAnchorRole: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let selection = ScrollAnchorRole(rawValue: 0)
    public static let size = ScrollAnchorRole(rawValue: 1)
}

/// The bounce behavior of a scroll view (`SwiftUI.ScrollBounceBehavior`).
public struct ScrollBounceBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = ScrollBounceBehavior(rawValue: 0)
    public static let always = ScrollBounceBehavior(rawValue: 1)
    public static let basedOnSize = ScrollBounceBehavior(rawValue: 2)
}

/// The visual effect style at the edge of a scroll view (`SwiftUI.ScrollEdgeEffectStyle`).
public struct ScrollEdgeEffectStyle: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = ScrollEdgeEffectStyle(rawValue: 0)
    public static let soft = ScrollEdgeEffectStyle(rawValue: 1)
    public static let hard = ScrollEdgeEffectStyle(rawValue: 2)
}

/// The visibility of scroll indicators in scrollable views (`SwiftUI.ScrollIndicatorVisibility`).
public struct ScrollIndicatorVisibility: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = ScrollIndicatorVisibility(rawValue: 0)
    public static let visible = ScrollIndicatorVisibility(rawValue: 1)
    public static let hidden = ScrollIndicatorVisibility(rawValue: 2)
    public static let never = ScrollIndicatorVisibility(rawValue: 3)
}

/// The behavior of input devices interacting with scroll views (`SwiftUI.ScrollInputBehavior`).
public struct ScrollInputBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let `default` = ScrollInputBehavior(rawValue: 0)
    public static let continuous = ScrollInputBehavior(rawValue: 1)
}

/// The kind of input device initiating a scroll action (`SwiftUI.ScrollInputKind`).
public struct ScrollInputKind: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let touch = ScrollInputKind(rawValue: 0)
    public static let mouse = ScrollInputKind(rawValue: 1)
    public static let trackpad = ScrollInputKind(rawValue: 2)
}

/// Context information provided when the scroll phase changes (`SwiftUI.ScrollPhaseChangeContext`).
public struct ScrollPhaseChangeContext: Sendable, Hashable {
    public var oldPhase: ScrollPhase
    public var newPhase: ScrollPhase

    public init(oldPhase: ScrollPhase, newPhase: ScrollPhase) {
        self.oldPhase = oldPhase
        self.newPhase = newPhase
    }
}

/// Configuration options for view transitions occurring during scrolling (`SwiftUI.ScrollTransitionConfiguration`).
public struct ScrollTransitionConfiguration: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let identity = ScrollTransitionConfiguration(rawValue: 0)
    public static let animated = ScrollTransitionConfiguration(rawValue: 1)
}

// MARK: - ScrollViewProxy and ScrollViewReader
/// A proxy value that supports programmatic scrolling of scroll views (`SwiftUI.ScrollViewProxy`).
public struct ScrollViewProxy: @unchecked Sendable {
    private let request: Binding<_ScrollRequest?>?

    public init() {
        request = nil
    }

    fileprivate init(request: Binding<_ScrollRequest?>) {
        self.request = request
    }

    /// Scrolls to the view with `id` once what has changed with it is drawn.
    public func scrollTo<ID: Hashable>(_ id: ID, anchor: UnitPoint? = nil) {
        guard let request else { return }
        let serial = (request.wrappedValue?.serial ?? 0) + 1
        request.wrappedValue = _ScrollRequest(id: AnyHashable(id), anchor: anchor, serial: serial)
    }
}

/// What was last asked of a `ScrollViewReader`.
private struct _ScrollRequest: @unchecked Sendable {
    let id: AnyHashable
    let anchor: UnitPoint?
    let serial: Int
}

/// A view whose child views can be programmatically scrolled using a proxy (`SwiftUI.ScrollViewReader`).
public struct ScrollViewReader<Content: View>: View {
    public var content: (ScrollViewProxy) -> Content

    public init(@ViewBuilder content: @escaping (ScrollViewProxy) -> Content) {
        self.content = content
    }

    @State private var request: _ScrollRequest?
    @State private var targets = _ScrollTargets()

    public var body: some View {
        let request = $request
        let targets = self.targets
        return content(ScrollViewProxy(request: request))
            .environment(\._marksScrollTargets, true)
            ._scrollReader(targets)
            // Heard after drawing, when rows added along with the request are in place.
            .onChange(of: request.wrappedValue?.serial) {
                if let wanted = request.wrappedValue {
                    targets.scroll(to: wanted.id, anchor: wanted.anchor)
                }
            }
    }
}

// MARK: - Search Behaviors and Unavailable Content
/// The presentation behavior of the toolbar in a searchable interface (`SwiftUI.SearchPresentationToolbarBehavior`).
public struct SearchPresentationToolbarBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = SearchPresentationToolbarBehavior(rawValue: 0)
    public static let avoidHidingContent = SearchPresentationToolbarBehavior(rawValue: 1)
}

/// The activation condition for search scopes (`SwiftUI.SearchScopeActivation`).
public struct SearchScopeActivation: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = SearchScopeActivation(rawValue: 0)
    public static let onSearchPresentation = SearchScopeActivation(rawValue: 1)
    public static let onTextEntry = SearchScopeActivation(rawValue: 2)
}

/// The behavior of toolbars during search presentations (`SwiftUI.SearchToolbarBehavior`).
public struct SearchToolbarBehavior: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = SearchToolbarBehavior(rawValue: 0)
    public static let avoidHidingContent = SearchToolbarBehavior(rawValue: 1)
}

/// Content indicating that no search results are available (`SwiftUI.SearchUnavailableContent`).
public struct SearchUnavailableContent: Sendable, Hashable {
    public init() {}
}

// MARK: - SectionedFetchResults and SecureField
/// A collection of sectioned fetch results (`SwiftUI.SectionedFetchResults`).
public struct SectionedFetchResults<SectionIdentifier: Hashable & Sendable, Result: Sendable>: RandomAccessCollection, Sendable {
    public struct Section: Identifiable, Sendable {
        public var id: SectionIdentifier
        public var elements: [Result]

        public init(id: SectionIdentifier, elements: [Result] = []) {
            self.id = id
            self.elements = elements
        }
    }

    public typealias Element = Section
    public typealias Index = Int

    public var sections: [Section]

    public init(sections: [Section] = []) {
        self.sections = sections
    }

    public var startIndex: Int { sections.startIndex }
    public var endIndex: Int { sections.endIndex }

    public subscript(position: Int) -> Section {
        sections[position]
    }
}

/// A control into which the user securely enters private text (`SwiftUI.SecureField`).
public struct SecureField<Label: View>: View {
    public var label: Label
    public var text: Binding<String>
    private var prompt: Text?
    private var showsLabel = false
    @State private var editor = _LineEditorState()

    public init(@ViewBuilder label: () -> Label, text: Binding<String>, prompt: Text? = nil) {
        self.label = label()
        self.text = text
        self.prompt = prompt
        self.showsLabel = prompt != nil
    }

    public var body: some View {
        _LineEditor(label: label, showsLabel: showsLabel, text: text,
                    prompt: prompt?.storage.description ?? "", isSecure: true, state: $editor)
    }
}

public extension SecureField where Label == Text {
    init(_ titleKey: String, text: Binding<String>, prompt: Text? = nil) {
        self.init(label: { Text(titleKey) }, text: text, prompt: prompt)
        // Without a prompt the title is the placeholder of the empty box.
        if prompt == nil { self.prompt = Text(titleKey) }
    }
}
