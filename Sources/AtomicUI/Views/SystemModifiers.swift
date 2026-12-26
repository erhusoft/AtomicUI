import Foundation
@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
import Observation
#endif

// MARK: - The buttons of the window

/// What the views of a window let the user do with it.
struct WindowBehaviors: Equatable {
    var dismiss: WindowInteractionBehavior?
    var minimize: WindowInteractionBehavior?
    var fullScreen: WindowInteractionBehavior?
    var resize: WindowInteractionBehavior?
    var background: Color?
}

struct WindowBehaviorsKey: PreferenceKey {
    static let defaultValue = WindowBehaviors()

    static func reduce(value: inout WindowBehaviors, nextValue: () -> WindowBehaviors) {
        let next = nextValue()
        value.dismiss = value.dismiss ?? next.dismiss
        value.minimize = value.minimize ?? next.minimize
        value.fullScreen = value.fullScreen ?? next.fullScreen
        value.resize = value.resize ?? next.resize
        value.background = value.background ?? next.background
    }
}

nonisolated extension View {
    nonisolated private func window(_ change: @escaping (inout WindowBehaviors) -> Void) -> some View {
        transformPreference(WindowBehaviorsKey.self, change)
    }

    /// Whether the window can be closed (`SwiftUI.View.windowDismissBehavior(_:)`).
    nonisolated public func windowDismissBehavior(_ behavior: WindowInteractionBehavior) -> some View {
        window { $0.dismiss = behavior }
    }

    /// Whether the window can be minimized (`SwiftUI.View.windowMinimizeBehavior(_:)`).
    nonisolated public func windowMinimizeBehavior(_ behavior: WindowInteractionBehavior) -> some View {
        window { $0.minimize = behavior }
    }

    /// Whether the window can fill the screen (`SwiftUI.View.windowFullScreenBehavior(_:)`).
    nonisolated public func windowFullScreenBehavior(_ behavior: WindowInteractionBehavior) -> some View {
        window { $0.fullScreen = behavior }
    }

    /// Whether the window can change its size (`SwiftUI.View.windowResizeBehavior(_:)`).
    nonisolated public func windowResizeBehavior(_ behavior: WindowInteractionBehavior) -> some View {
        window { $0.resize = behavior }
    }

    /// Paints what is behind the views of a container (`SwiftUI.View.containerBackground(_:for:)`).
    nonisolated public func containerBackground<S: ShapeStyle>(_ style: S, for container: ContainerBackgroundPlacement) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity).background(style)
    }

    nonisolated public func containerBackground<V: View>(
        for container: ContainerBackgroundPlacement, alignment: Alignment = .center, @ViewBuilder content: () -> V
    ) -> some View {
        frame(maxWidth: .infinity, maxHeight: .infinity).background(content(), alignment: alignment)
    }
}

// MARK: - URLs and activities

#if os(macOS)
/// The views that open the URLs and carry on the activities the system hands to the app.
@MainActor final class _SystemEvents: NSObject {
    static let shared = _SystemEvents()

    private var urls: [(id: UUID, action: (URL) -> Void)] = []
    private var activities: [(id: UUID, type: String, action: (NSUserActivity) -> Void)] = []
    private var isInstalled = false

    func add(_ id: UUID, open action: @escaping (URL) -> Void) {
        urls.append((id, action))
        guard !isInstalled else { return }
        isInstalled = true
        NSAppleEventManager.shared().setEventHandler(
            self, andSelector: #selector(open(_:reply:)), forEventClass: AEEventClass(kInternetEventClass),
            andEventID: AEEventID(kAEGetURL))
    }

    func add(_ id: UUID, type: String, continue action: @escaping (NSUserActivity) -> Void) {
        activities.append((id, type, action))
    }

    func remove(_ id: UUID) {
        urls.removeAll { $0.id == id }
        activities.removeAll { $0.id == id }
    }

    @objc private func open(_ event: NSAppleEventDescriptor, reply: NSAppleEventDescriptor) {
        guard let text = event.paramDescriptor(forKeyword: AEKeyword(keyDirectObject))?.stringValue,
              let url = URL(string: text) else { return }
        _SceneRegistry.shared.prepare(forEvent: url.absoluteString)
        deliver(url)
    }

    func deliver(_ url: URL) { urls.forEach { $0.action(url) } }

    /// Returns whether a view took it.
    func deliver(_ activity: NSUserActivity) -> Bool {
        let takers = activities.filter { $0.type == activity.activityType }
        takers.forEach { $0.action(activity) }
        return !takers.isEmpty
    }
}

private struct _SystemEventModifier: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce {
    let register: @MainActor (UUID) -> Void
    @State private var id = UUID()

    func body(content: Content) -> some View {
        let (id, register) = (id, register)
        content
            .onAppear { MainActor.assumeIsolated { register(id) } }
            .onDisappear { MainActor.assumeIsolated { _SystemEvents.shared.remove(id) } }
    }
}

private struct _UserActivityModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let type: String
    let isActive: Bool
    let update: (NSUserActivity) -> Void
    @State private var activity: NSUserActivity?

    func body(content: Content) -> some View {
        content.onChange(of: isActive, initial: true) { _, isActive in
            guard isActive else {
                activity?.invalidate()
                activity = nil
                return
            }
            let made = activity ?? NSUserActivity(activityType: type)
            update(made)
            made.becomeCurrent()
            activity = made
        }
        .onDisappear { activity?.invalidate() }
    }
}

nonisolated extension View {
    /// Runs an action when the system asks the app to open a URL (`SwiftUI.View.onOpenURL(perform:)`).
    nonisolated public func onOpenURL(perform action: @escaping (URL) -> Void) -> some View {
        nonisolated(unsafe) let action = action
        return modifier(_SystemEventModifier { _SystemEvents.shared.add($0, open: action) })
    }

    /// Runs an action when an activity started somewhere else goes on here
    /// (`SwiftUI.View.onContinueUserActivity(_:perform:)`).
    nonisolated public func onContinueUserActivity(
        _ activityType: String, perform action: @escaping (NSUserActivity) -> Void
    ) -> some View {
        nonisolated(unsafe) let action = action
        return modifier(_SystemEventModifier { _SystemEvents.shared.add($0, type: activityType, continue: action) })
    }

    /// Tells the system what the user does in this view (`SwiftUI.View.userActivity(_:isActive:_:)`).
    nonisolated public func userActivity(
        _ activityType: String, isActive: Bool = true, _ update: @escaping (NSUserActivity) -> Void
    ) -> some View {
        modifier(_UserActivityModifier(type: activityType, isActive: isActive, update: update))
    }

    nonisolated public func userActivity<P>(
        _ activityType: String, element: P?, _ update: @escaping (P, NSUserActivity) -> Void
    ) -> some View {
        userActivity(activityType, isActive: element != nil) { activity in
            if let element { update(element, activity) }
        }
    }
}

// MARK: - Commands by selector

/// What the views do when a menu, or a key, sends a selector to the window.
struct CommandActions {
    var actions: [Selector: () -> Void] = [:]
}

struct CommandActionsKey: PreferenceKey {
    static var defaultValue: CommandActions { CommandActions() }

    static func reduce(value: inout CommandActions, nextValue: () -> CommandActions) {
        value.actions.merge(nextValue().actions) { mine, _ in mine }
    }
}

nonisolated extension View {
    /// Runs an action when the app sends `selector` to the window of this view
    /// (`SwiftUI.View.onCommand(_:perform:)`).
    nonisolated public func onCommand(_ selector: Selector, perform action: (() -> Void)?) -> some View {
        transformPreference(CommandActionsKey.self) { $0.actions[selector] = action }
    }
}
#endif

// MARK: - Renaming, tags and shortcuts

private struct RenameKey: EnvironmentKey { static var defaultValue: RenameAction? { nil } }

extension EnvironmentValues {
    /// Starts to change the name of what the view shows (`SwiftUI.EnvironmentValues.rename`).
    public var rename: RenameAction? {
        get { self[RenameKey.self] }
        set { self[RenameKey.self] = newValue }
    }
}

nonisolated extension View {
    /// What the rename buttons within do (`SwiftUI.View.renameAction(_:)`).
    nonisolated public func renameAction(_ action: @escaping () -> Void) -> some View {
        nonisolated(unsafe) let action = action
        return environment(\.rename, RenameAction { action() })
    }

    /// Gives the keyboard to the field with the name (`SwiftUI.View.renameAction(_:)`).
    nonisolated public func renameAction(_ isFocused: FocusState<Bool>.Binding) -> some View {
        renameAction { isFocused.wrappedValue = true }
    }

    /// Tags the view for selection. A tag stands for the optional of its type too, as pickers compare them so
    /// (`SwiftUI.View.tag(_:includeOptional:)`).
    nonisolated public func tag<V: Hashable & Sendable>(_ tag: V, includeOptional: Bool) -> some View {
        modifier(_TagTraitWritingModifier(tag: tag, includeOptional: includeOptional))
    }

    /// Presses the button in this view with the given keys. They are the same in every language
    /// (`SwiftUI.View.keyboardShortcut(_:modifiers:localization:)`).
    nonisolated public func keyboardShortcut(
        _ key: KeyEquivalent, modifiers: EventModifiers = .command, localization: KeyboardShortcut.Localization
    ) -> some View { keyboardShortcut(key, modifiers: modifiers) }

    /// A menu of the view, whose preview only touch screens show (`SwiftUI.View.contextMenu(menuItems:preview:)`).
    public func contextMenu<M: View, P: View>(
        @ViewBuilder menuItems: @escaping () -> M, @ViewBuilder preview: () -> P
    ) -> some View { contextMenu(menuItems: menuItems) }

    /// Buttons for the section, after its content (`SwiftUI.View.sectionActions(content:)`).
    public func sectionActions<Content: View>(@ViewBuilder content: () -> Content) -> some View {
        VStack(alignment: .leading) {
            self
            HStack { content() }
        }
    }
}

extension KeyboardShortcut {
    /// Whether a shortcut changes with the keyboard of each language (`SwiftUI.KeyboardShortcut.Localization`).
    public struct Localization: Hashable, Sendable {
        private let kind: UInt8
        public static let automatic = Localization(kind: 0)
        public static let withoutMirroring = Localization(kind: 1)
        public static let custom = Localization(kind: 2)
    }

    public init(_ key: KeyEquivalent, modifiers: EventModifiers = .command, localization: Localization) {
        self.init(key, modifiers: modifiers)
    }
}

// MARK: - Labeled content

private struct LabeledContentStyleKey: EnvironmentKey {
    static var defaultValue: (any LabeledContentStyle)? { nil }
}

extension EnvironmentValues {
    var _labeledContentStyle: (any LabeledContentStyle)? {
        get { self[LabeledContentStyleKey.self] }
        set { self[LabeledContentStyleKey.self] = newValue }
    }
}

nonisolated extension View {
    /// How the labeled contents within look (`SwiftUI.View.labeledContentStyle(_:)`).
    nonisolated public func labeledContentStyle<S: LabeledContentStyle>(_ style: S) -> some View {
        environment(\._labeledContentStyle, style)
    }
}

// MARK: - What macOS, or a window drawn by the app, has no use for

/// How the system's voice reads a text, which these programs do not hand to it.
extension Text {
    public func speechAdjustedPitch(_ value: Double) -> Text { self }
    public func speechAlwaysIncludesPunctuation(_ value: Bool = true) -> Text { self }
    public func speechAnnouncementsQueued(_ value: Bool = true) -> Text { self }
    public func speechSpellsOutCharacters(_ value: Bool = true) -> Text { self }
}

/// These say something only other systems act on: touch screens, spoken text of the system's own controls, the preview
/// canvas or a Touch Bar. The views stay as they are, as they do in SwiftUI on a Mac without those.
nonisolated extension View {
    nonisolated public func persistentSystemOverlays(_ visibility: Visibility) -> some View { self }
    nonisolated public func speechAdjustedPitch(_ value: Double) -> some View { self }
    nonisolated public func speechAlwaysIncludesPunctuation(_ value: Bool = true) -> some View { self }
    nonisolated public func speechAnnouncementsQueued(_ value: Bool = true) -> some View { self }
    nonisolated public func speechSpellsOutCharacters(_ value: Bool = true) -> some View { self }
    nonisolated public func handGestureShortcut(_ shortcut: HandGestureShortcut, isEnabled: Bool = true) -> some View { self }
    nonisolated public func onPencilDoubleTap(perform action: @escaping (_ value: PencilDoubleTapGestureValue) -> Void) -> some View { self }
    nonisolated public func onPencilSqueeze(perform action: @escaping (_ phase: PencilSqueezeGesturePhase) -> Void) -> some View { self }
    nonisolated public func previewDevice(_ value: PreviewDevice?) -> some View { self }

    #if canImport(DeveloperToolsSupport)
    /// The size of a preview in Xcode; the app itself does not change.
    nonisolated public func previewLayout(_ value: PreviewLayout) -> some View { self }
    #endif
    nonisolated public func previewContext<C: PreviewContext>(_ value: C) -> some View { self }
    nonisolated public func previewInterfaceOrientation(_ value: InterfaceOrientation) -> some View { self }
    nonisolated public func touchBar<Content: View>(@ViewBuilder content: () -> Content) -> some View { self }
    nonisolated public func touchBar<Content: View>(_ touchBar: TouchBar<Content>) -> some View { self }
    nonisolated public func touchBarCustomizationLabel(_ label: Text) -> some View { self }
    nonisolated public func touchBarItemPresence(_ presence: TouchBarItemPresence) -> some View { self }
    nonisolated public func touchBarItemPrincipal(_ principal: Bool = true) -> some View { self }
    nonisolated public func writingToolsAffordanceVisibility(_ visibility: Visibility) -> some View { self }
    nonisolated public func matchedTransitionSource(id: some Hashable, in namespace: Namespace.ID) -> some View { self }
    nonisolated public func scrollInputBehavior(_ behavior: ScrollInputBehavior, for input: ScrollInputKind) -> some View { self }
    nonisolated public func searchDictationBehavior(_ dictationBehavior: TextInputDictationBehavior) -> some View { self }
}

#if os(macOS)
nonisolated extension View {
    /// What the text is for, which the fields do not offer to complete yet (`SwiftUI.View.textContentType(_:)`).
    nonisolated public func textContentType(_ textContentType: NSTextContentType?) -> some View { self }
}
#endif

// MARK: - Settings the environment carries

private struct AllowedDynamicRangeKey: EnvironmentKey { static var defaultValue: Image.DynamicRange? { nil } }
private struct WritingToolsBehaviorKey: EnvironmentKey { static var defaultValue: WritingToolsBehavior? { nil } }
private struct ToolbarLabelStyleKey: EnvironmentKey { static var defaultValue: ToolbarLabelStyle? { nil } }
private struct DocumentConfigurationKey: EnvironmentKey { static var defaultValue: DocumentConfiguration? { nil } }

extension EnvironmentValues {
    /// How bright the images may be, which are drawn as standard ones
    /// (`SwiftUI.EnvironmentValues.allowedDynamicRange`).
    public var allowedDynamicRange: Image.DynamicRange? {
        get { self[AllowedDynamicRangeKey.self] }
        set { self[AllowedDynamicRangeKey.self] = newValue }
    }

    var _writingToolsBehavior: WritingToolsBehavior? {
        get { self[WritingToolsBehaviorKey.self] }
        set { self[WritingToolsBehaviorKey.self] = newValue }
    }

    /// How much the writing tools may do with the text of the views, which do not have them
    /// (`SwiftUI.EnvironmentValues.writingToolsBehavior`).
    public var writingToolsBehavior: WritingToolsBehavior? { _writingToolsBehavior }

    var _toolbarLabelStyle: ToolbarLabelStyle? {
        get { self[ToolbarLabelStyleKey.self] }
        set { self[ToolbarLabelStyleKey.self] = newValue }
    }

    /// What the items of the toolbar the view is in show, or `nil` outside one
    /// (`SwiftUI.EnvironmentValues.toolbarLabelStyle`).
    public var toolbarLabelStyle: ToolbarLabelStyle? { _toolbarLabelStyle }

    var _documentConfiguration: DocumentConfiguration? {
        get { self[DocumentConfigurationKey.self] }
        set { self[DocumentConfigurationKey.self] = newValue }
    }

    /// The document of the window, or `nil` when it is not of one
    /// (`SwiftUI.EnvironmentValues.documentConfiguration`).
    public var documentConfiguration: DocumentConfiguration? { _documentConfiguration }

    private struct IsPresentedKey: EnvironmentKey {
        static let defaultValue = false
    }

    var _isPresented: Bool {
        get { self[IsPresentedKey.self] }
        set { self[IsPresentedKey.self] = newValue }
    }

    /// Whether the view is currently presented in a sheet, popover, or other modal presentation
    /// (`SwiftUI.EnvironmentValues.isPresented`).
    public var isPresented: Bool { _isPresented }

    /// Whether the system asks who the user is before showing the view, which only some devices do
    /// (`SwiftUI.EnvironmentValues.isUserAuthenticationEnabled`).
    public var isUserAuthenticationEnabled: Bool { false }

    /// Whether the user asks for borders around the buttons, which macOS has no setting for
    /// (`SwiftUI.EnvironmentValues.accessibilityShowBorders`).
    public var accessibilityShowBorders: Bool { false }

    /// Whether the simple mode of the phones is on (`SwiftUI.EnvironmentValues.accessibilityAssistiveAccessEnabled`).
    public var accessibilityAssistiveAccessEnabled: Bool { false }
}

nonisolated extension View {
    /// How bright the images within may be (`SwiftUI.View.allowedDynamicRange(_:)`).
    nonisolated public func allowedDynamicRange(_ range: Image.DynamicRange?) -> some View {
        environment(\.allowedDynamicRange, range)
    }

    /// How much the writing tools may do with the text within (`SwiftUI.View.writingToolsBehavior(_:)`).
    nonisolated public func writingToolsBehavior(_ behavior: WritingToolsBehavior) -> some View {
        environment(\._writingToolsBehavior, behavior)
    }
}

private struct AutocorrectionDisabledKey: EnvironmentKey { static let defaultValue = false }
private struct MenuOrderKey: EnvironmentKey { static let defaultValue = MenuOrder.automatic }
private struct SpringLoadingKey: EnvironmentKey { static let defaultValue = SpringLoadingBehavior.automatic }
private struct LinkIndicatorKey: EnvironmentKey { static let defaultValue = Visibility.automatic }
private struct MinRowHeightKey: EnvironmentKey { static let defaultValue: Double = 24 }
private struct MinHeaderHeightKey: EnvironmentKey { static let defaultValue: CGFloat? = nil }
private struct LuminanceReducedKey: EnvironmentKey { static let defaultValue = false }

extension EnvironmentValues {
    /// Whether the system may correct what is typed (`SwiftUI.EnvironmentValues.autocorrectionDisabled`). The text
    /// fields never do.
    public var autocorrectionDisabled: Bool {
        get { self[AutocorrectionDisabledKey.self] }
        set { self[AutocorrectionDisabledKey.self] = newValue }
    }

    public var menuOrder: MenuOrder {
        get { self[MenuOrderKey.self] }
        set { self[MenuOrderKey.self] = newValue }
    }

    public var springLoadingBehavior: SpringLoadingBehavior {
        get { self[SpringLoadingKey.self] }
        set { self[SpringLoadingKey.self] = newValue }
    }

    public var navigationLinkIndicatorVisibility: Visibility {
        get { self[LinkIndicatorKey.self] }
        set { self[LinkIndicatorKey.self] = newValue }
    }

    /// The least height of the rows of a list (`SwiftUI.EnvironmentValues.defaultMinListRowHeight`).
    public var defaultMinListRowHeight: Double {
        get { self[MinRowHeightKey.self] }
        set { self[MinRowHeightKey.self] = newValue }
    }

    /// The least height of the headers of a list (`SwiftUI.EnvironmentValues.defaultMinListHeaderHeight`).
    public var defaultMinListHeaderHeight: CGFloat? {
        get { self[MinHeaderHeightKey.self] }
        set { self[MinHeaderHeightKey.self] = newValue }
    }

    /// Whether the views look active: those of the window with the keyboard do
    /// (`SwiftUI.EnvironmentValues.appearsActive`).
    public var appearsActive: Bool { controlActiveState == .key }

    /// Whether the screen is dimmed because no one uses it, which a Mac's never is.
    public var isLuminanceReduced: Bool {
        get { self[LuminanceReducedKey.self] }
        set { self[LuminanceReducedKey.self] = newValue }
    }

    #if os(macOS)
    /// The undo manager of the window of the view (`SwiftUI.EnvironmentValues.undoManager`).
    public var undoManager: UndoManager? {
        let window = _windowReference?.window
        nonisolated(unsafe) let unsafeWindow = window
        return MainActor.assumeIsolated { unsafeWindow?.undoManager }
    }

    /// The preferences of the user for the whole system (`SwiftUI.EnvironmentValues`).
    public var accessibilityReduceMotion: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceMotion }
    public var accessibilityReduceTransparency: Bool { NSWorkspace.shared.accessibilityDisplayShouldReduceTransparency }
    public var accessibilityDifferentiateWithoutColor: Bool { NSWorkspace.shared.accessibilityDisplayShouldDifferentiateWithoutColor }
    public var accessibilityInvertColors: Bool { NSWorkspace.shared.accessibilityDisplayShouldInvertColors }
    public var accessibilityVoiceOverEnabled: Bool { NSWorkspace.shared.isVoiceOverEnabled }
    public var accessibilitySwitchControlEnabled: Bool { NSWorkspace.shared.isSwitchControlEnabled }
    /// Whether something that reads the screen is running.
    public var accessibilityEnabled: Bool { accessibilityVoiceOverEnabled || accessibilitySwitchControlEnabled }
    public var accessibilityDimFlashingLights: Bool { false }
    public var accessibilityPlayAnimatedImages: Bool { !accessibilityReduceMotion }
    public var accessibilityQuickActionsEnabled: Bool { false }
    public var accessibilityLargeContentViewerEnabled: Bool { false }
    #elseif os(Windows)
    /// The undo manager of the window of the view (`SwiftUI.EnvironmentValues.undoManager`).
    public var undoManager: UndoManager? {
        let host = _systemPopoverHost
        return MainActor.assumeIsolated { _WindowsUndoManagers.shared.manager(for: host?.view?.window ?? AtomicKit.NSApplication.shared.keyWindow) }
    }

    /// The preferences of the user for the whole system (`SwiftUI.EnvironmentValues`).
    public var accessibilityReduceMotion: Bool { MainActor.assumeIsolated { WindowsKeyboard.reduceMotion } }
    public var accessibilityReduceTransparency: Bool { MainActor.assumeIsolated { WindowsKeyboard.reduceTransparency } }
    public var accessibilityDifferentiateWithoutColor: Bool { MainActor.assumeIsolated { WindowsKeyboard.highContrast } }
    public var accessibilityInvertColors: Bool { false }
    public var accessibilityVoiceOverEnabled: Bool { MainActor.assumeIsolated { WindowsKeyboard.screenReader } }
    public var accessibilitySwitchControlEnabled: Bool { false }
    public var accessibilityEnabled: Bool { accessibilityVoiceOverEnabled || accessibilitySwitchControlEnabled }
    public var accessibilityDimFlashingLights: Bool { false }
    public var accessibilityPlayAnimatedImages: Bool { !accessibilityReduceMotion }
    public var accessibilityQuickActionsEnabled: Bool { false }
    public var accessibilityLargeContentViewerEnabled: Bool { false }
    #endif
}

#if os(Windows)
import AtomicKit

@MainActor private final class _WindowsUndoManagers {
    static let shared = _WindowsUndoManagers()
    private struct Entry {
        weak var window: AtomicKit.NSWindow?
        let manager: UndoManager
    }
    private var managers: [ObjectIdentifier: Entry] = [:]

    init() {
        NotificationCenter.default.addObserver(
            forName: AtomicKit.NSWindow.willCloseNotification, object: nil, queue: nil
        ) { notification in
            guard let closed = notification.object as? AtomicKit.NSWindow else { return }
            let key = ObjectIdentifier(closed)
            MainActor.assumeIsolated {
                _WindowsUndoManagers.shared.managers[key] = nil
            }
        }
    }

    func manager(for window: AtomicKit.NSWindow?) -> UndoManager? {
        guard let window else { return nil }
        let key = ObjectIdentifier(window)
        if let existing = managers[key], existing.window === window { return existing.manager }
        if managers.count >= 16 {
            managers = managers.filter { $0.value.window != nil }
        }
        let made = UndoManager()
        managers[key] = Entry(window: window, manager: made)
        return made
    }
}
#endif

nonisolated extension View {
    /// Whether the system may correct what is typed within (`SwiftUI.View.autocorrectionDisabled(_:)`).
    nonisolated public func autocorrectionDisabled(_ disable: Bool = true) -> some View {
        environment(\.autocorrectionDisabled, disable)
    }

    /// In which order the menus within show their items. On a Mac it is always the given one
    /// (`SwiftUI.View.menuOrder(_:)`).
    nonisolated public func menuOrder(_ order: MenuOrder) -> some View { environment(\.menuOrder, order) }

    /// Whether a menu closes when one of its items runs. On a Mac it always does
    /// (`SwiftUI.View.menuActionDismissBehavior(_:)`).
    nonisolated public func menuActionDismissBehavior(_ behavior: MenuActionDismissBehavior) -> some View { self }

    /// Whether a control acts when something dragged stays over it (`SwiftUI.View.springLoadingBehavior(_:)`).
    nonisolated public func springLoadingBehavior(_ behavior: SpringLoadingBehavior) -> some View {
        environment(\.springLoadingBehavior, behavior)
    }

    /// Whether the links within show an arrow (`SwiftUI.View.navigationLinkIndicatorVisibility(_:)`).
    nonisolated public func navigationLinkIndicatorVisibility(_ visibility: Visibility) -> some View {
        environment(\.navigationLinkIndicatorVisibility, visibility)
    }

    /// The color scheme of a bar (`SwiftUI.View.toolbarColorScheme(_:for:)`). A window's bar follows the window's.
    nonisolated public func toolbarColorScheme(_ colorScheme: ColorScheme?, for bars: ToolbarPlacement...) -> some View { self }
}
