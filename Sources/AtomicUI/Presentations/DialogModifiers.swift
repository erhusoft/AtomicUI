import Foundation
#if os(macOS)
import AppKit
#endif
@_spi(Host) import AtomicCore
import AtomicGraph

// MARK: - Titles, visibility and data

nonisolated extension View {
    /// Presents an alert with a title, buttons and a message (`SwiftUI.View.alert(_:isPresented:actions:message:)`).
    public func alert<A: View, M: View>(
        _ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        _choices(title, isPresented: isPresented, dismissesOutside: false, actions: actions(), message: message())
    }

    /// (`SwiftUI.View.alert(_:isPresented:actions:)`)
    public func alert<A: View>(_ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> A) -> some View {
        alert(title, isPresented: isPresented, actions: actions, message: { EmptyView() })
    }

    /// Presents an alert about `data`, while there is some
    /// (`SwiftUI.View.alert(_:isPresented:presenting:actions:message:)`).
    public func alert<A: View, M: View, T>(
        _ title: Text, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alert(title, isPresented: isPresented.with(data), actions: { if let data { actions(data) } },
              message: { if let data { message(data) } })
    }

    /// (`SwiftUI.View.alert(_:isPresented:presenting:actions:)`)
    public func alert<A: View, T>(
        _ title: Text, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alert(title, isPresented: isPresented.with(data), actions: { if let data { actions(data) } })
    }

    /// (`SwiftUI.View.alert(_:isPresented:presenting:actions:message:)`)
    public func alert<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A,
        @ViewBuilder message: (T) -> M
    ) -> some View {
        alert(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    /// (`SwiftUI.View.alert(_:isPresented:presenting:actions:)`)
    public func alert<A: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        alert(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions)
    }

    /// Presents an alert that describes `error` (`SwiftUI.View.alert(isPresented:error:actions:)`).
    public func alert<E: LocalizedError, A: View>(
        isPresented: Binding<Bool>, error: E?, @ViewBuilder actions: () -> A
    ) -> some View {
        alert(Text(verbatim: error?.errorDescription ?? ""), isPresented: isPresented.with(error), actions: actions)
    }

    /// (`SwiftUI.View.alert(isPresented:error:actions:message:)`)
    public func alert<E: LocalizedError, A: View, M: View>(
        isPresented: Binding<Bool>, error: E?, @ViewBuilder actions: (E) -> A, @ViewBuilder message: (E) -> M
    ) -> some View {
        alert(Text(verbatim: error?.errorDescription ?? ""), isPresented: isPresented, presenting: error, actions: actions,
              message: message)
    }

    /// Presents an alert for the item of a binding, while there is one (`SwiftUI.View.alert(item:content:)`).
    public func alert<Item: Identifiable>(item: Binding<Item?>, content: (Item) -> Alert) -> some View {
        alert(isPresented: Binding(get: { item.wrappedValue != nil }, set: { if !$0 { item.wrappedValue = nil } })) {
            item.wrappedValue.map(content) ?? Alert(title: Text(verbatim: ""))
        }
    }

    /// Presents a dialog with a message. A Mac always shows its title
    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:actions:message:)`).
    public func confirmationDialog<A: View, M: View>(
        _ title: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        _choices(title, isPresented: isPresented, dismissesOutside: true, actions: actions(), message: message())
    }

    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:actions:)`)
    public func confirmationDialog<A: View>(
        _ title: Text, isPresented: Binding<Bool>, titleVisibility: Visibility, @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, actions: actions, message: { EmptyView() })
    }

    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:actions:message:)`)
    public func confirmationDialog<A: View, M: View>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        confirmationDialog(Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:actions:)`)
    public func confirmationDialog<A: View>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility, @ViewBuilder actions: () -> A
    ) -> some View {
        confirmationDialog(Text(titleKey), isPresented: isPresented, actions: actions, message: { EmptyView() })
    }

    /// Presents a dialog about `data`, while there is some
    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)`).
    public func confirmationDialog<A: View, M: View, T>(
        _ title: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?,
        @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented.with(data), actions: { if let data { actions(data) } },
                           message: { if let data { message(data) } })
    }

    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:presenting:actions:)`)
    public func confirmationDialog<A: View, T>(
        _ title: Text, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic, presenting data: T?,
        @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationDialog(title, isPresented: isPresented, presenting: data, actions: actions, message: { _ in EmptyView() })
    }

    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:presenting:actions:message:)`)
    public func confirmationDialog<A: View, M: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        presenting data: T?, @ViewBuilder actions: (T) -> A, @ViewBuilder message: (T) -> M
    ) -> some View {
        confirmationDialog(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    /// (`SwiftUI.View.confirmationDialog(_:isPresented:titleVisibility:presenting:actions:)`)
    public func confirmationDialog<A: View, T>(
        _ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, titleVisibility: Visibility = .automatic,
        presenting data: T?, @ViewBuilder actions: (T) -> A
    ) -> some View {
        confirmationDialog(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions)
    }

    /// Asks before what this view is in is dismissed while `shouldPresent` is true; its buttons decide
    /// (`SwiftUI.View.dismissalConfirmationDialog(_:shouldPresent:actions:message:)`).
    public func dismissalConfirmationDialog<A: View, M: View>(
        _ title: Text, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        modifier(DismissalConfirmation(title: title, shouldPresent: shouldPresent, actions: actions(), message: message()))
    }

    /// (`SwiftUI.View.dismissalConfirmationDialog(_:shouldPresent:actions:)`)
    public func dismissalConfirmationDialog<A: View>(
        _ title: Text, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View {
        dismissalConfirmationDialog(title, shouldPresent: shouldPresent, actions: actions, message: { EmptyView() })
    }

    /// (`SwiftUI.View.dismissalConfirmationDialog(_:shouldPresent:actions:message:)`)
    public func dismissalConfirmationDialog<A: View, M: View>(
        _ titleKey: LocalizedStringKey, shouldPresent: Bool, @ViewBuilder actions: () -> A, @ViewBuilder message: () -> M
    ) -> some View {
        dismissalConfirmationDialog(Text(titleKey), shouldPresent: shouldPresent, actions: actions, message: message)
    }

    /// (`SwiftUI.View.dismissalConfirmationDialog(_:shouldPresent:actions:)`)
    public func dismissalConfirmationDialog<A: View>(
        _ titleKey: LocalizedStringKey, shouldPresent: Bool, @ViewBuilder actions: () -> A
    ) -> some View {
        dismissalConfirmationDialog(Text(titleKey), shouldPresent: shouldPresent, actions: actions)
    }
}

private extension Binding where Value == Bool {
    /// True only while there is something to present.
    func with(_ data: Any?) -> Binding<Bool> {
        guard data != nil else { return Binding(get: { false }, set: { wrappedValue = $0 }) }
        return self
    }
}

// MARK: - How a dialog looks

struct DialogSettings {
    var icon: Image?
    var isCritical = false
    var suppression: (label: Text, isSuppressed: Binding<Bool>)?
}

private struct DialogSettingsKey: EnvironmentKey {
    static var defaultValue: DialogSettings { DialogSettings() }
}

extension EnvironmentValues {
    var _dialogSettings: DialogSettings {
        get { self[DialogSettingsKey.self] }
        set { self[DialogSettingsKey.self] = newValue }
    }
}

/// What a dialog shows over its title: its icon, whether it is critical, or the app icon on macOS.
struct _DialogIcon: _RemoveGlobalActorIsolation, View {
    @Environment(\._dialogSettings) private var settings

    var body: some View {
        if let icon = settings.icon {
            icon.resizable().scaledToFit().frame(width: 56, height: 56)
        } else if settings.isCritical {
            Image(systemName: "exclamationmark.triangle.fill").font(.system(size: 48)).foregroundStyle(.yellow)
        } else {
            #if os(macOS)
            if let appIcon = MainActor.assumeIsolated({ AppKit.NSApplication.shared.applicationIconImage }) {
                Image(nsImage: appIcon).resizable().scaledToFit().frame(width: 64, height: 64)
            }
            #endif
        }
    }
}

/// The checkbox under the buttons with which the user asks not to be asked again.
struct _DialogSuppression: _RemoveGlobalActorIsolation, View {
    @Environment(\._dialogSettings) private var settings

    var body: some View {
        if let suppression = settings.suppression {
            Toggle(isOn: suppression.isSuppressed) { suppression.label.font(.system(size: 11)) }
        }
    }
}

nonisolated extension View {
    /// Shows `icon` in the dialogs of this view (`SwiftUI.View.dialogIcon(_:)`).
    nonisolated public func dialogIcon(_ icon: Image?) -> some View {
        transformEnvironment(\._dialogSettings) { $0.icon = icon }
    }

    /// Sets how serious the dialogs of this view are (`SwiftUI.View.dialogSeverity(_:)`).
    nonisolated public func dialogSeverity(_ severity: DialogSeverity) -> some View {
        transformEnvironment(\._dialogSettings) { $0.isCritical = severity == .critical }
    }

    /// Lets the user ask the dialogs of this view not to be shown again
    /// (`SwiftUI.View.dialogSuppressionToggle(_:isSuppressed:)`).
    nonisolated public func dialogSuppressionToggle(_ label: Text, isSuppressed: Binding<Bool>) -> some View {
        transformEnvironment(\._dialogSettings) { $0.suppression = (label, isSuppressed) }
    }

    /// (`SwiftUI.View.dialogSuppressionToggle(_:isSuppressed:)`)
    nonisolated public func dialogSuppressionToggle(
        _ titleKey: LocalizedStringKey, isSuppressed: Binding<Bool>
    ) -> some View {
        dialogSuppressionToggle(Text(titleKey), isSuppressed: isSuppressed)
    }

    /// (`SwiftUI.View.dialogSuppressionToggle(isSuppressed:)`)
    nonisolated public func dialogSuppressionToggle(isSuppressed: Binding<Bool>) -> some View {
        dialogSuppressionToggle(Text(verbatim: "Don’t ask again"), isSuppressed: isSuppressed)
    }

    /// Whether the app can quit while this view's dialogs are shown
    /// (`SwiftUI.View.dialogPreventsAppTermination(_:)`).
    nonisolated public func dialogPreventsAppTermination(_ prevents: Bool?) -> some View {
        transformPreference(PresentationSettingsKey.self) { $0.preventsTermination = prevents }
    }
}

// MARK: - What is presented

/// What the content of a sheet asks of it.
struct PresentationSettings {
    var isDismissDisabled = false
    var background: AnyView?
    var cornerRadius: Double?
    var detents: Set<PresentationDetent>?
    var sizing: (any PresentationSizing)?
    /// Whether the app cannot quit while it is shown, which is so unless it says otherwise.
    var preventsTermination: Bool?
    /// Asks for confirmation instead of dismissing.
    var confirm: (() -> Void)?
}

extension PresentationSettings: Equatable {
    static func == (one: Self, other: Self) -> Bool {
        one.isDismissDisabled == other.isDismissDisabled && one.cornerRadius == other.cornerRadius
            && one.preventsTermination == other.preventsTermination
            && one.detents == other.detents && (one.confirm == nil) == (other.confirm == nil)
            && haveSameContent(one.background, other.background)
            && String(describing: one.sizing) == String(describing: other.sizing)
    }
}

struct PresentationSettingsKey: PreferenceKey {
    static var defaultValue: PresentationSettings { PresentationSettings() }

    static func reduce(value: inout PresentationSettings, nextValue: () -> PresentationSettings) {
        let next = nextValue()
        value.isDismissDisabled = value.isDismissDisabled || next.isDismissDisabled
        value.background = value.background ?? next.background
        value.cornerRadius = value.cornerRadius ?? next.cornerRadius
        value.detents = value.detents ?? next.detents
        value.sizing = value.sizing ?? next.sizing
        value.preventsTermination = value.preventsTermination ?? next.preventsTermination
        value.confirm = value.confirm ?? next.confirm
    }
}

private struct DismissalConfirmation<Actions: View, Message: View>: _RemoveGlobalActorIsolation, ViewModifier, _AppliedOnce {
    let title: Text
    let shouldPresent: Bool
    let actions: Actions
    let message: Message
    @State private var isPresented = false

    func body(content: Content) -> some View {
        let isPresented = $isPresented
        return content
            .transformPreference(PresentationSettingsKey.self) {
                if shouldPresent { $0.confirm = { isPresented.wrappedValue = true } }
            }
            ._choices(title, isPresented: isPresented, dismissesOutside: true, actions: actions, message: message)
    }
}

nonisolated extension View {
    nonisolated private func presentation(_ change: @escaping (inout PresentationSettings) -> Void) -> some View {
        transformPreference(PresentationSettingsKey.self, change)
    }

    /// Keeps the user from closing what this view is presented in without one of its own controls
    /// (`SwiftUI.View.interactiveDismissDisabled(_:)`).
    nonisolated public func interactiveDismissDisabled(_ isDisabled: Bool = true) -> some View {
        presentation { $0.isDismissDisabled = isDisabled }
    }

    /// Fills what this view is presented in with `style` (`SwiftUI.View.presentationBackground(_:)`).
    nonisolated public func presentationBackground<S: ShapeStyle>(_ style: S) -> some View {
        presentation { $0.background = AnyView(Rectangle().fill(style)) }
    }

    /// Puts a view behind what this view is presented in (`SwiftUI.View.presentationBackground(alignment:content:)`).
    nonisolated public func presentationBackground<V: View>(
        alignment: Alignment = .center, @ViewBuilder content: () -> V
    ) -> some View {
        let background = AnyView(Color.clear.overlay(alignment: alignment, content: content))
        return presentation { $0.background = background }
    }

    /// Rounds the corners of what this view is presented in (`SwiftUI.View.presentationCornerRadius(_:)`).
    nonisolated public func presentationCornerRadius(_ cornerRadius: CGFloat?) -> some View {
        presentation { $0.cornerRadius = cornerRadius.map { Double($0) } }
    }

    /// The heights a sheet stops at on a phone. A sheet of a Mac takes the size of its content, as in SwiftUI
    /// (`SwiftUI.View.presentationDetents(_:)`).
    nonisolated public func presentationDetents(_ detents: Set<PresentationDetent>) -> some View {
        presentation { $0.detents = detents }
    }

    /// (`SwiftUI.View.presentationDetents(_:selection:)`)
    nonisolated public func presentationDetents(
        _ detents: Set<PresentationDetent>, selection: Binding<PresentationDetent>
    ) -> some View {
        presentationDetents(detents)
    }

    // The ones below are for the sheets of a phone; on a Mac SwiftUI does nothing with them either.

    /// (`SwiftUI.View.presentationDragIndicator(_:)`)
    nonisolated public func presentationDragIndicator(_ visibility: Visibility) -> some View { self }

    /// (`SwiftUI.View.presentationBackgroundInteraction(_:)`)
    nonisolated public func presentationBackgroundInteraction(
        _ interaction: PresentationBackgroundInteraction
    ) -> some View { self }

    /// (`SwiftUI.View.presentationCompactAdaptation(_:)`)
    nonisolated public func presentationCompactAdaptation(_ adaptation: PresentationAdaptation) -> some View { self }

    /// (`SwiftUI.View.presentationCompactAdaptation(horizontal:vertical:)`)
    nonisolated public func presentationCompactAdaptation(
        horizontal horizontalAdaptation: PresentationAdaptation, vertical verticalAdaptation: PresentationAdaptation
    ) -> some View { self }

    /// (`SwiftUI.View.presentationContentInteraction(_:)`)
    nonisolated public func presentationContentInteraction(_ behavior: PresentationContentInteraction) -> some View { self }

    /// Whether the app cannot quit while the sheet with this view is shown
    /// (`SwiftUI.View.presentationPreventsAppTermination(_:)`).
    nonisolated public func presentationPreventsAppTermination(_ prevents: Bool?) -> some View {
        presentation { $0.preventsTermination = prevents }
    }
}
