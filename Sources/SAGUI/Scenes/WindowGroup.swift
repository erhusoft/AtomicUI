import SAGCore
#if os(Windows)
import WinAppKit
#else
import AppKit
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

    /// Instantiates a native window hosting this content scene.
    @MainActor
    public func makeNativeWindow() -> NSWindow {
        #if canImport(Darwin)
        let hostingView = NSHostingView(rootView: content)
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 800, height: 600),
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        #else
        let chromeRoot = _WindowChromeRootView(title: title, content: content)
        let hostingView = NSHostingView(rootView: chromeRoot)
        let window = NSWindow(
            contentRect: NSRect(x: 100, y: 100, width: 800, height: 600),
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        #endif
        if let titleText = title {
            window.title = "\(titleText)"
        }
        hostingView.frame = NSRect(x: 0, y: 0, width: 800, height: 600)
        window.contentView = hostingView
        return window
    }

    @MainActor
    public func _makeAndPresentNativeWindows() -> [NSWindow] {
        let window = makeNativeWindow()
        window.makeKeyAndOrderFront(nil)
        return [window]
    }
}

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
                if let unwrappedTitle = title {
                    unwrappedTitle
                        .font(.system(size: 13, weight: .semibold))
                        .foregroundColor(Color.black)
                        .padding(.leading, 12)
                }
                Spacer()
                WindowControlButtons()
                #else
                WindowControlButtons()
                if let unwrappedTitle = title {
                    Spacer()
                    unwrappedTitle
                        .font(.system(size: 13, weight: .semibold))
                    Spacer()
                } else {
                    Spacer()
                }
                #endif
            }
            .frame(height: 38)
            .background(Color(white: 0.96))
            .windowDragHandle()

            Divider()

            // User application content
            content
                .frame(maxWidth: .infinity, maxHeight: .infinity)
        }
    }
}
