import Foundation
@_spi(Host) import AtomicCore

// MARK: - Window titles

struct NavigationSubtitleKey: PreferenceKey {
    static let defaultValue = ""

    static func reduce(value: inout String, nextValue: () -> String) {
        let next = nextValue()
        if !next.isEmpty { value = next }
    }
}

/// The file a window shows, whose icon goes beside its title.
struct NavigationDocumentKey: PreferenceKey {
    static let defaultValue: URL? = nil

    static func reduce(value: inout URL?, nextValue: () -> URL?) { value = nextValue() ?? value }
}

/// What the views of a window ask of its toolbar.
struct ToolbarSettings: Equatable {
    var isHidden = false
    var hidesBackground = false
    /// What is behind the toolbar.
    var background: AnyShapeStyle?
    /// The preferred color scheme of the toolbar, when explicitly requested.
    var colorScheme: ColorScheme?
    /// What is said of the bars under the toolbar, by their names.
    var accessoryBars: [String: AccessoryBar] = [:]

    struct AccessoryBar: Equatable {
        var isHidden = false
        var hidesBackground = false
        var background: AnyShapeStyle?
        var colorScheme: ColorScheme?
    }
    var hidesTitle = false
    /// Whether there is no button for the sidebar.
    var hidesSidebarToggle = false
    /// Where what the user changes of the toolbar is kept, when it can be changed.
    var customizationID: String?
    var fullScreen = WindowToolbarFullScreenVisibility.automatic
    var role = ToolbarRole.automatic
}

struct ToolbarSettingsKey: PreferenceKey {
    static let defaultValue = ToolbarSettings()

    static func reduce(value: inout ToolbarSettings, nextValue: () -> ToolbarSettings) {
        let next = nextValue()
        value.isHidden = value.isHidden || next.isHidden
        value.hidesBackground = value.hidesBackground || next.hidesBackground
        value.hidesTitle = value.hidesTitle || next.hidesTitle
        value.hidesSidebarToggle = value.hidesSidebarToggle || next.hidesSidebarToggle
        value.background = value.background ?? next.background
        value.colorScheme = value.colorScheme ?? next.colorScheme
        value.accessoryBars.merge(next.accessoryBars) {
            .init(isHidden: $0.isHidden || $1.isHidden, hidesBackground: $0.hidesBackground || $1.hidesBackground,
                  background: $0.background ?? $1.background, colorScheme: $0.colorScheme ?? $1.colorScheme)
        }
        value.customizationID = value.customizationID ?? next.customizationID
        if value.fullScreen == .automatic { value.fullScreen = next.fullScreen }
        if value.role == .automatic { value.role = next.role }
    }
}

nonisolated extension View {
    /// Names the window with a text the user can change (`SwiftUI.View.navigationTitle(_:)`).
    public func navigationTitle(_ title: Binding<String>) -> some View {
        modifier(_EditableNavigationTitleModifier(title: title))
    }

    /// Sets the second line of the title of the window (`SwiftUI.View.navigationSubtitle(_:)`).
    nonisolated public func navigationSubtitle(_ subtitle: Text) -> some View {
        preference(key: NavigationSubtitleKey.self, value: subtitle.rawString)
    }

    /// (`SwiftUI.View.navigationSubtitle(_:)`)
    nonisolated public func navigationSubtitle(_ subtitleKey: LocalizedStringKey) -> some View {
        navigationSubtitle(Text(subtitleKey))
    }

    /// (`SwiftUI.View.navigationSubtitle(_:)`)
    @_disfavoredOverload
    nonisolated public func navigationSubtitle<S: StringProtocol>(_ subtitle: S) -> some View {
        navigationSubtitle(Text(verbatim: String(subtitle)))
    }

    /// Says which file the window shows, for the icon beside its title (`SwiftUI.View.navigationDocument(_:)`).
    nonisolated public func navigationDocument(_ url: URL) -> some View {
        preference(key: NavigationDocumentKey.self, value: url)
    }

    #if canImport(CoreTransferable) && canImport(UniformTypeIdentifiers)
    /// Publishes a `Transferable` document for the window when it carries a URL
    /// (`SwiftUI.View.navigationDocument(_:)`).
    @_disfavoredOverload
    nonisolated public func navigationDocument<D: Transferable>(_ document: D) -> some View {
        preference(key: NavigationDocumentKey.self, value: document as? URL)
    }

    /// (`SwiftUI.View.navigationDocument(_:preview:)`)
    nonisolated public func navigationDocument<D: Transferable, I1, I2>(
        _ document: D, preview: SharePreview<I1, I2>
    ) -> some View {
        preference(key: NavigationDocumentKey.self, value: document as? URL)
    }
    #endif

    /// When the toolbar shows while the window fills the screen
    /// (`SwiftUI.View.windowToolbarFullScreenVisibility(_:)`).
    nonisolated public func windowToolbarFullScreenVisibility(_ visibility: WindowToolbarFullScreenVisibility) -> some View {
        transformPreference(ToolbarSettingsKey.self) { $0.fullScreen = visibility }
    }

    /// Shows `destination` over the pages of the stack while `isPresented` is true
    /// (`SwiftUI.View.navigationDestination(isPresented:destination:)`).
    public func navigationDestination<V: View>(
        isPresented: Binding<Bool>, @ViewBuilder destination: () -> V
    ) -> some View {
        modifier(PresentedDestination(isPresented: isPresented, page: AnyView(destination())))
    }

    /// Shows the destination of the item of a binding, while there is one
    /// (`SwiftUI.View.navigationDestination(item:destination:)`).
    public func navigationDestination<D: Hashable, C: View>(
        item: Binding<D?>, @ViewBuilder destination: @escaping (D) -> C
    ) -> some View {
        modifier(PresentedDestination(
            isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } }),
            page: item.wrappedValue.map { AnyView(destination($0)) }))
    }

    /// Hides the button that goes back to the page before (`SwiftUI.View.navigationBarBackButtonHidden(_:)`).
    nonisolated public func navigationBarBackButtonHidden(_ hidesBackButton: Bool = true) -> some View {
        preference(key: BackButtonHiddenKey.self, value: hidesBackButton)
    }

    /// (`SwiftUI.View.navigationTransition(_:)`; pages are changed without a transition, as on a Mac)
    nonisolated public func navigationTransition(_ style: some NavigationTransition) -> some View { self }
}

struct BackButtonHiddenKey: PreferenceKey {
    static let defaultValue = false
    static func reduce(value: inout Bool, nextValue: () -> Bool) { value = value || nextValue() }
}

private struct PresentedDestination: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce {
    @Binding var isPresented: Bool
    let page: AnyView?
    @Environment(\.navigator) private var navigator: Navigator?
    @State private var identifier = UUID()

    func body(content: Content) -> some View {
        let binding = $isPresented, id = identifier, navigator = navigator
        if isPresented, let page { navigator?.presented[id] = page }
        return content.onChange(of: isPresented, initial: true) { _, shown in
            if shown {
                navigator?.present(id) { binding.wrappedValue = false }
            } else {
                navigator?.withdraw(id)
            }
        }
    }
}

// MARK: - Toolbars

nonisolated extension View {
    nonisolated private func toolbarSettings(_ change: @escaping (inout ToolbarSettings) -> Void) -> some View {
        transformPreference(ToolbarSettingsKey.self, change)
    }

    /// Changes what is said of the toolbar and of the bars under it that are among `bars`.
    nonisolated private func toolbarSettings(
        _ bars: [ToolbarPlacement], _ change: @escaping (inout ToolbarSettings) -> Void,
        accessory: @escaping (inout ToolbarSettings.AccessoryBar) -> Void
    ) -> some View {
        toolbarSettings { settings in
            if bars.isEmpty || bars.contains(where: { $0.accessoryBar == nil }) { change(&settings) }
            for name in bars.compactMap(\.accessoryBar) { accessory(&settings.accessoryBars[name, default: .init()]) }
        }
    }

    /// Shows or hides the toolbar of the window (`SwiftUI.View.toolbarVisibility(_:for:)`).
    nonisolated public func toolbarVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings(bars, { $0.isHidden = visibility == .hidden }, accessory: { $0.isHidden = visibility == .hidden })
    }

    /// (`SwiftUI.View.toolbar(_:for:)`)
    nonisolated public func toolbar(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings(bars, { $0.isHidden = visibility == .hidden }, accessory: { $0.isHidden = visibility == .hidden })
    }

    /// Shows or hides the background of the toolbar of the window
    /// (`SwiftUI.View.toolbarBackgroundVisibility(_:for:)`).
    nonisolated public func toolbarBackgroundVisibility(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings(bars, { $0.hidesBackground = visibility == .hidden },
                        accessory: { $0.hidesBackground = visibility == .hidden })
    }

    /// (`SwiftUI.View.toolbarBackground(_:for:)`)
    nonisolated public func toolbarBackground(_ visibility: Visibility, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings(bars, { $0.hidesBackground = visibility == .hidden },
                        accessory: { $0.hidesBackground = visibility == .hidden })
    }

    /// Paints the background of the toolbar with a style (`SwiftUI.View.toolbarBackground(_:for:)`).
    nonisolated public func toolbarBackground<S: ShapeStyle>(_ style: S, for bars: ToolbarPlacement...) -> some View {
        nonisolated(unsafe) let style = AnyShapeStyle(style)
        return toolbarSettings(bars, { $0.background = style }, accessory: { $0.background = style })
    }

    /// Sets the preferred color scheme of the window toolbar or accessory bars (`SwiftUI.View.toolbarColorScheme(_:for:)`).
    nonisolated public func toolbarColorScheme(_ colorScheme: ColorScheme?, for bars: ToolbarPlacement...) -> some View {
        toolbarSettings(bars, { $0.colorScheme = colorScheme }, accessory: { $0.colorScheme = colorScheme })
    }

    /// Takes something the system puts in the toolbar out of it (`SwiftUI.View.toolbar(removing:)`).
    nonisolated public func toolbar(removing defaultItemKind: ToolbarDefaultItemKind?) -> some View {
        toolbarSettings {
            if defaultItemKind == .title { $0.hidesTitle = true }
            if defaultItemKind == .sidebarToggle { $0.hidesSidebarToggle = true }
        }
    }

    /// Sets what the toolbar is for (`SwiftUI.View.toolbarRole(_:)`).
    nonisolated public func toolbarRole(_ role: ToolbarRole) -> some View {
        toolbarSettings { $0.role = role }
    }

    /// Sets how large the title is on a phone (`SwiftUI.View.toolbarTitleDisplayMode(_:)`).
    nonisolated public func toolbarTitleDisplayMode(_ mode: ToolbarTitleDisplayMode) -> some View { self }
}

/// Hosts an editable window title bound to `title`, wired to `renameAction` so users can rename inline via a popover/sheet.
private struct _EditableNavigationTitleModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let title: Binding<String>
    @State private var isRenaming = false
    @State private var draft = ""

    func body(content: Content) -> some View {
        let titleBinding = title
        return content
            .navigationTitle(title.wrappedValue)
            .renameAction {
                draft = titleBinding.wrappedValue
                isRenaming = true
            }
            .popover(isPresented: $isRenaming) {
                VStack(spacing: 10) {
                    TextField("Title", text: $draft)
                        .onSubmit {
                            titleBinding.wrappedValue = draft
                            isRenaming = false
                        }
                    HStack {
                        Button("Cancel") { isRenaming = false }
                        Button("Rename") {
                            titleBinding.wrappedValue = draft
                            isRenaming = false
                        }
                    }
                }
                .padding(12)
                .frame(minWidth: 220)
            }
    }
}
