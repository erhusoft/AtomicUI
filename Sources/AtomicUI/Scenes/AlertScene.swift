import Foundation
import AtomicCore
import AtomicKit

/// A scene that presents an alert that belongs to no window (`SwiftUI.AlertScene`).
public struct AlertScene<Actions: View, Message: View>: Scene {
    let title: Text
    let isPresented: Binding<Bool>
    /// None when what it is about is missing: then it is not shown.
    let actions: Actions?
    let message: Message?

    public init(_ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
                @ViewBuilder message: () -> Message) {
        self.title = title
        self.isPresented = isPresented
        self.actions = actions()
        self.message = message()
    }

    public init(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
                @ViewBuilder message: () -> Message) {
        self.init(Text(titleKey), isPresented: isPresented, actions: actions, message: message)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions,
                                   @ViewBuilder message: () -> Message) {
        self.init(Text(title), isPresented: isPresented, actions: actions, message: message)
    }

    /// An alert about `data`, which is not shown without it.
    public init<T>(_ title: Text, isPresented: Binding<Bool>, presenting data: T?, @ViewBuilder actions: (T) -> Actions,
                   @ViewBuilder message: (T) -> Message) {
        self.title = title
        self.isPresented = isPresented
        self.actions = data.map(actions)
        self.message = data.map(message)
    }

    public init<T>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?,
                   @ViewBuilder actions: (T) -> Actions, @ViewBuilder message: (T) -> Message) {
        self.init(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, T>(_ title: S, isPresented: Binding<Bool>, presenting data: T?,
                                      @ViewBuilder actions: (T) -> Actions, @ViewBuilder message: (T) -> Message) {
        self.init(Text(title), isPresented: isPresented, presenting: data, actions: actions, message: message)
    }

    public var body: Never { fatalError("AlertScene is a primitive scene") }
}

extension AlertScene where Message == EmptyView {
    public init(_ title: Text, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions) {
        self.init(title, isPresented: isPresented, actions: actions, message: { EmptyView() })
    }

    public init(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions) {
        self.init(Text(titleKey), isPresented: isPresented, actions: actions)
    }

    @_disfavoredOverload
    public init<S: StringProtocol>(_ title: S, isPresented: Binding<Bool>, @ViewBuilder actions: () -> Actions) {
        self.init(Text(title), isPresented: isPresented, actions: actions)
    }

    public init<T>(_ title: Text, isPresented: Binding<Bool>, presenting data: T?,
                   @ViewBuilder actions: (T) -> Actions) {
        self.init(title, isPresented: isPresented, presenting: data, actions: actions, message: { _ in EmptyView() })
    }

    public init<T>(_ titleKey: LocalizedStringKey, isPresented: Binding<Bool>, presenting data: T?,
                   @ViewBuilder actions: (T) -> Actions) {
        self.init(Text(titleKey), isPresented: isPresented, presenting: data, actions: actions)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, T>(_ title: S, isPresented: Binding<Bool>, presenting data: T?,
                                      @ViewBuilder actions: (T) -> Actions) {
        self.init(Text(title), isPresented: isPresented, presenting: data, actions: actions)
    }
}

#if os(macOS) || os(Windows)
extension AlertScene: _SceneInternal, _SceneEntryProviding {
    func _entries() -> [_SceneEntry] {
        // Read here, so that the app follows it.
        let isShown = isPresented.wrappedValue && actions != nil
        return [_SceneEntry(kind: .other, title: title.plainString, run: { entry in
            if isShown { present(entry) }
            return []
        }, follow: { entry, _ in if isShown { present(entry) } })]
    }

    public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] { _entries().flatMap { $0.makeWindows() } }

    @MainActor private func present(_ entry: _SceneEntry) {
        // After what is telling it, since the alert keeps the app until it is answered.
        DispatchQueue.main.async {
            MainActor.assumeIsolated { if isPresented.wrappedValue { run(entry) } }
        }
    }

    /// The alert and what its buttons do, in order.
    @MainActor func makeAlert(_ entry: _SceneEntry) -> (alert: AtomicKit.NSAlert, actions: [() -> Void]) {
        var values = EnvironmentValues()
        entry.changesToEnvironment(&values)
        let source = _MenuSource()
        let hosting = NSHostingView(unsized: VStack { _SceneContent(content: actions, environment: entry.changesToEnvironment) }
            ._menuSource(source))
        _ = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        let buttons = _MenuEntry.actions(in: source.entries())
        let alert = AtomicKit.NSAlert()
        alert.messageText = title.plainString
        alert.informativeText = (message as? Text)?.plainString ?? ""
        alert.alertStyle = values._dialogSettings.isCritical ? .critical : .warning
        buttons.forEach { alert.addButton(withTitle: $0.title) }
        if let suppression = values._dialogSettings.suppression {
            alert.showsSuppressionButton = true
            alert.suppressionButton?.title = suppression.label.plainString
        }
        return (alert, buttons.map { button in { _ = hosting; button.action() } })
    }

    /// Presents the alert of the system and runs what the user chose. It stays away while its scene asks not to
    /// show it again.
    @MainActor func run(_ entry: _SceneEntry) {
        var values = EnvironmentValues()
        entry.changesToEnvironment(&values)
        let suppression = values._dialogSettings.suppression
        if suppression?.isSuppressed.wrappedValue == true {
            isPresented.wrappedValue = false
            return
        }
        let (alert, actions) = makeAlert(entry)
        let answer = alert.runModal().rawValue - AtomicKit.NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        if alert.suppressionButton?.state == .on { suppression?.isSuppressed.wrappedValue = true }
        isPresented.wrappedValue = false
        if actions.indices.contains(answer) { actions[answer]() }
    }
}
#endif
