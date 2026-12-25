import Foundation
import AtomicCore
import AtomicKit
#if os(macOS)
import AppKit
#endif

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
        #if os(macOS) || os(Windows)
        // After what is telling it, since the alert keeps the app until it is answered.
        DispatchQueue.main.async {
            MainActor.assumeIsolated { if isPresented.wrappedValue { run(entry) } }
        }
        #endif
    }

    #if os(macOS)
    /// The alert and what its buttons do, in order.
    @MainActor func makeAlert(_ entry: _SceneEntry) -> (alert: AppKit.NSAlert, actions: [() -> Void]) {
        var values = EnvironmentValues()
        entry.changesToEnvironment(&values)
        let source = _MenuSource()
        let hosting = NSHostingView(unsized: VStack { _SceneContent(content: actions, environment: entry.changesToEnvironment) }
            ._menuSource(source))
        _ = hosting.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        let buttons = _MenuEntry.actions(in: source.entries())
        let alert = AppKit.NSAlert()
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

    @MainActor private func run(_ entry: _SceneEntry) {
        var values = EnvironmentValues()
        entry.changesToEnvironment(&values)
        let suppression = values._dialogSettings.suppression
        if suppression?.isSuppressed.wrappedValue == true {
            isPresented.wrappedValue = false
            return
        }
        let (alert, actions) = makeAlert(entry)
        let answer = alert.runModal().rawValue - AppKit.NSApplication.ModalResponse.alertFirstButtonReturn.rawValue
        if alert.suppressionButton?.state == .on { suppression?.isSuppressed.wrappedValue = true }
        isPresented.wrappedValue = false
        if actions.indices.contains(answer) { actions[answer]() }
    }
    #elseif os(Windows)
    @MainActor private func run(_ entry: _SceneEntry) {
        var values = EnvironmentValues()
        entry.changesToEnvironment(&values)
        let suppression = values._dialogSettings.suppression
        if suppression?.isSuppressed.wrappedValue == true {
            isPresented.wrappedValue = false
            return
        }
        let source = _MenuSource()
        let probe = NSHostingView(unsized: VStack { _SceneContent(content: actions, environment: entry.changesToEnvironment) }
            ._menuSource(source))
        _ = probe.calculateFittingSize(proposal: ProposedLayoutSize(width: 200, height: 200))
        let buttons = _MenuEntry.actions(in: source.entries())
        let titleText = title.plainString
        let messageText = (message as? Text)?.plainString ?? ""
        let parent = NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first(where: \.isVisible)
        let presented = isPresented
        let alertWindow = AtomicKit.NSWindow(
            contentRect: NSRect(x: 0, y: 0, width: 320, height: 160),
            styleMask: [.titled, .docModalWindow],
            backing: .buffered,
            defer: false
        )
        alertWindow.isReleasedWhenClosed = false
        var suppressed = false
        let finish: @MainActor (Int?) -> Void = { index in
            if suppressed { suppression?.isSuppressed.wrappedValue = true }
            presented.wrappedValue = false
            if let parent, parent.attachedSheet === alertWindow {
                parent.endSheet(alertWindow)
            } else {
                alertWindow.close()
            }
            if let index, buttons.indices.contains(index) {
                _ = probe
                buttons[index].action()
            }
        }
        let view = _WindowsAlertSceneView(
            title: titleText,
            message: messageText,
            suppressionLabel: suppression?.label.plainString,
            buttons: buttons.map(\.title),
            onSuppressChanged: { suppressed = $0 },
            onSelect: { index in MainActor.assumeIsolated { finish(index) } }
        )
        let hosting = NSHostingView(unsized: view)
        let size = hosting.calculateFittingSize(proposal: .unspecified, isWhole: true)
        alertWindow.setContentSize(NSSize(width: max(280, size.width), height: max(120, size.height)))
        alertWindow.contentView = hosting
        if let parent, parent.isVisible, parent.attachedSheet == nil {
            parent.beginSheet(alertWindow)
        } else {
            alertWindow.center()
            alertWindow.makeKeyAndOrderFront(nil)
        }
    }
    #endif
}

#if os(Windows)
private struct _WindowsAlertSceneView: _RemoveGlobalActorIsolation, View {
    let title: String
    let message: String
    let suppressionLabel: String?
    let buttons: [String]
    let onSuppressChanged: (Bool) -> Void
    let onSelect: (Int?) -> Void
    @State private var isSuppressed = false

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text(title).font(.headline)
            if !message.isEmpty {
                Text(message).font(.subheadline).foregroundStyle(.secondary)
            }
            if let suppressionLabel {
                Toggle(suppressionLabel, isOn: $isSuppressed)
                    .onChange(of: isSuppressed) { _, value in onSuppressChanged(value) }
            }
            HStack(spacing: 8) {
                Spacer()
                if buttons.isEmpty {
                    Button("OK") { onSelect(nil) }.buttonStyle(.borderedProminent)
                } else {
                    ForEach(Array(buttons.enumerated().reversed()), id: \.offset) { index, label in
                        if index == 0 {
                            Button(label) { onSelect(index) }.buttonStyle(.borderedProminent)
                        } else {
                            Button(label) { onSelect(index) }
                        }
                    }
                }
            }
        }
        .padding(20)
        .frame(minWidth: 280, maxWidth: 420)
        .background { Color.clear._barrier(cancel: { onSelect(nil) }) {} }
    }
}
#endif
#endif
