import AtomicCore
@_spi(NativeWindowDrag) import AtomicKit
#if os(macOS)
import AppKit
#endif

// MARK: - Window Custom Chrome Modifiers

nonisolated public extension View {
    /// Configures the window to hide the traditional title bar, extending content into the title region.
    func windowTitleBarHidden(_ hidden: Bool = true) -> some View {
        self.modifier(_WindowTitleBarHiddenModifier(hidden: hidden))
    }

    /// Marks a view area as a draggable caption handle for window moving and Aero Snap.
    func windowDragHandle() -> some View {
        self.modifier(_WindowDragHandleModifier())
    }
}

private struct _WindowTitleBarHiddenModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        content
            .preference(key: _WindowTitleBarHiddenPreferenceKey.self, value: hidden)
    }
}

private struct _WindowDragHandleModifier: _RemoveGlobalActorIsolation, ViewModifier {
    @Environment(\._windowReference) private var windowReference
    @Environment(\._systemPopoverHost) private var popoverHost

    func body(content: Content) -> some View {
        let windowReference = windowReference
        let popoverHost = popoverHost
        return content
            .preference(key: _WindowDragHandlePreferenceKey.self, value: true)
            .simultaneousGesture(
                DragGesture(minimumDistance: 1)
                    .onChanged { _ in
                        MainActor.assumeIsolated {
                            #if os(macOS)
                            if let window = windowReference?.window ?? AppKit.NSApp.keyWindow,
                               let event = AppKit.NSApp.currentEvent {
                                window.performDrag(with: event)
                            }
                            #elseif os(Windows)
                            if let window = popoverHost?.view?.window ?? AtomicKit.NSApplication.shared.keyWindow {
                                window.requestNativeWindowDrag()
                            }
                            #endif
                        }
                    }
            )
    }
}

public struct _WindowTitleBarHiddenPreferenceKey: PreferenceKey {
    public static let defaultValue: Bool = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue() || value
    }
}

public struct _WindowDragHandlePreferenceKey: PreferenceKey {
    public static let defaultValue: Bool = false
    public static func reduce(value: inout Bool, nextValue: () -> Bool) {
        value = nextValue() || value
    }
}

// Linux window controls are pending alongside native window hosting.
#if os(macOS) || os(Windows)
// MARK: - Window Control Buttons (Minimize, Maximize, Close)

/// Custom controls for minimize, maximize/restore, and close that blend with SwiftUI design.
public struct WindowControlButtons: _RemoveGlobalActorIsolation, View {
    @Environment(\.colorScheme) private var colorScheme

    public init() {}

    public var body: some View {
        HStack(spacing: 8) {
            #if os(Windows)
            // Windows style: Minimize, Maximize, Close placed on the trailing side
            WindowControlButton(type: .minimize)
            WindowControlButton(type: .maximize)
            WindowControlButton(type: .close)
            #elseif os(macOS)
            // macOS style: Close, Minimize, Zoom placed on the leading side
            WindowControlButton(type: .close)
            WindowControlButton(type: .minimize)
            WindowControlButton(type: .maximize)
            #endif
        }
        .padding(.horizontal, 8)
        .frame(height: 32)
    }
}

public struct WindowControlButton: _RemoveGlobalActorIsolation, View {
    public enum ButtonType: Sendable {
        case close
        case minimize
        case maximize
    }

    public let type: ButtonType

    public init(type: ButtonType) {
        self.type = type
    }

    public var body: some View {
        let btnType = self.type
        return Button(action: {
            Task { @MainActor in
                switch btnType {
                case .close: NSApplication.shared.closeActiveWindow()
                case .minimize: NSApplication.shared.miniaturizeActiveWindow()
                case .maximize: NSApplication.shared.zoomActiveWindow()
                }
            }
        }) {
            ZStack {
                Circle()
                    .fill(backgroundColor)
                    .frame(width: 14, height: 14)
            }
        }
        .buttonStyle(.plain)
    }

    private var backgroundColor: Color {
        switch type {
        case .close: return Color.red
        case .minimize: return Color.yellow
        case .maximize: return Color.green
        }
    }
}

#endif // macOS / legacy Windows window controls
