import AtomicCore
#if os(macOS)
import AppKit
#elseif os(Windows)
import AtomicKit
#endif

/// A scene that presents a group of identically structured windows (`SwiftUI.WindowGroup`).
public struct WindowGroup<Content: View>: Scene, _SceneInternal {
    public typealias Body = Never

    public let id: String?
    public let title: Text?
    public let content: Content

    public init(id: String? = nil, @ViewBuilder content: () -> Content) {
        self.id = id
        self.title = nil
        self.content = content()
    }

    public init(_ title: Text, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.id = id
        self.title = title
        self.content = content()
    }

    public init<S: StringProtocol>(_ title: S, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.id = id
        self.title = Text(title)
        self.content = content()
    }

    public var body: Never {
        fatalError("WindowGroup.body cannot be evaluated directly")
    }

    #if os(macOS) || os(Windows)
    /// Instantiates a native window hosting this content scene. Linux hosting is pending.
    @MainActor
    public func makeNativeWindow() -> NSWindow {
        let hostingView = NSHostingView(rootView: content)
        #if os(macOS)
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 1050, height: 650),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        window.titleVisibility = .hidden
        #elseif os(Windows)
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 1050, height: 650),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        #endif
        if let titleText = title {
            window.title = "\(titleText)"
        }
        hostingView.frame = NSRect(x: 0, y: 0, width: 1050, height: 650)
        window.contentView = hostingView
        return window
    }

    @MainActor
    public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let window = makeNativeWindow()
        window.makeKeyAndOrderFront(nil)
        return [window]
    }
    #endif
}

#if os(macOS) || os(Windows)
/// Internal wrapper that automatically injects the titlebar and window controls in environments requiring custom chrome.
public struct _WindowChromeRootView<Content: View>: View {
    public let title: Text?
    public let content: Content

    public init(title: Text?, content: Content) {
        self.title = title
        self.content = content
    }

    public var body: some View {
        VStack(spacing: 0) {
            // Automatic macOS-style or Windows-style titlebar chrome
            HStack(spacing: 12) {
                #if os(Windows)
                (title ?? Text(""))
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(Color.black)
                    .padding(.leading, 12)
                Spacer()
                WindowControlButtons()
                #elseif os(macOS)
                WindowControlButtons()
                Spacer()
                (title ?? Text(""))
                    .font(.system(size: 13, weight: .semibold))
                Spacer()
                #endif
            }
            .frame(height: 38)
            .background(Color(white: 0.96))
            .controlSize(.small)
            .windowDragHandle()

            Divider()

            // User application content
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}

#endif // Linux window chrome is pending.
