import AtomicCore
#if os(macOS)
import AppKit
#elseif os(Windows)
import AtomicKit
#endif

// MARK: - Window Custom Chrome Modifiers

public extension View {
    /// Configures the window to hide the traditional title bar, extending content into the title region.
    func windowTitleBarHidden(_ hidden: Bool = true) -> some View {
        self.modifier(_WindowTitleBarHiddenModifier(hidden: hidden))
    }

    /// Marks a view area as a draggable caption handle for window moving and Aero Snap.
    func windowDragHandle() -> some View {
        self.modifier(_WindowDragHandleModifier())
    }
}

private struct _WindowTitleBarHiddenModifier: ViewModifier {
    let hidden: Bool

    func body(content: Content) -> some View {
        content
            .preference(key: _WindowTitleBarHiddenPreferenceKey.self, value: hidden)
    }
}

private struct _WindowDragHandleModifier: ViewModifier {
    func body(content: Content) -> some View {
        content
            .preference(key: _WindowDragHandlePreferenceKey.self, value: true)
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
public struct WindowControlButtons: View {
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

public struct WindowControlButton: View {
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
            #if os(macOS)
            Task { @MainActor in
                guard let window = NSApplication.shared.keyWindow ?? NSApplication.shared.windows.first else { return }
                switch btnType {
                case .close: window.close()
                case .minimize: window.miniaturize(nil)
                case .maximize: window.zoom(nil)
                }
            }
            #elseif os(Windows)
            Task { @MainActor in
                guard let window = NSApplication.shared.windows.first else { return }
                switch btnType {
                case .close: window.close()
                case .minimize: window.miniaturize(nil)
                case .maximize: window.zoom(nil)
                }
            }
            #endif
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
