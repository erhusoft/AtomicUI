import struct AtomicGraphics.CGRect
import AtomicCore
import AtomicKit

/// A scene that presents a group of identically structured windows (`SwiftUI.WindowGroup`).
public struct WindowGroup<Content: View>: Scene, _SceneInternal {
    public typealias Body = Never

    public let id: String?
    public let title: Text?
    public let content: Content
    /// The type of the values its windows are for, and how to make the content for one.
    var valueType: Any.Type?
    var makeContent: ((Any?) -> Content)?
    /// Keeps a value for the content, which can change it.
    var makeBox: ((Any?) -> Any)?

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

    public init(_ titleKey: LocalizedStringKey, id: String? = nil, @ViewBuilder content: () -> Content) {
        self.init(Text(titleKey), id: id, content: content)
    }

    @_disfavoredOverload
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
    @MainActor @preconcurrency
    public func makeNativeWindow() -> AtomicKit.NSWindow { makeNativeWindow(for: nil, environment: { _ in }) }

    @MainActor
    func makeNativeWindow(for value: Any?, environment: @escaping _SceneEnvironment) -> AtomicKit.NSWindow {
        Self.makeNativeWindow(title: title, showing: _SceneContent(content: makeContent?(value) ?? content, environment: environment))
    }

    /// Whether windows have the toolbar of the system.
    private static var _usesToolbars: Bool {
        #if os(macOS) || os(Windows)
        true
        #else
        false
        #endif
    }

    /// A window with the title of a scene that shows `root`.
    @MainActor
    static func makeNativeWindow<Root: View>(title: Text?, showing root: Root) -> AtomicKit.NSWindow {
        let titleString = title?.plainString ?? ""
        let hostingView = NSHostingView(
            inScene: root
                .environment(\._sceneStorage, _SceneStorageValues())
                .environment(\._isSceneRoot, true)
                .environment(\._usesWindowToolbar, _usesToolbars)
        )
        #if os(macOS)
        hostingView.resizability = .automatic
        #endif
        #if os(macOS)
        // 900 by 450 with its title bar.
        let contentRect = AtomicGraphics.CGRect(x: 100, y: 100, width: 900, height: 422)
        let window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .resizable, .miniaturizable],
            backing: .buffered,
            defer: false
        )
        #elseif os(Windows)
        let contentRect = AtomicGraphics.CGRect(x: 100, y: 100, width: 900, height: 450)
        let window = NSWindow(
            contentRect: contentRect,
            styleMask: [.titled, .closable, .resizable, .miniaturizable, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        window.titlebarAppearsTransparent = true
        #endif
        if !titleString.isEmpty {
            window.title = titleString
        }
        hostingView.frame = AtomicGraphics.CGRect(origin: .zero, size: contentRect.size).platformValue
        window.setNativeContentView(hostingView)
        #if os(macOS)
        hostingView.layout()
        #endif
        return window
    }

    @MainActor @preconcurrency
    public func _makeAndPresentNativeWindows() -> [AtomicKit.NSWindow] {
        let window = makeNativeWindow()
        window.makeKeyAndOrderFront(nil)
        return [window]
    }
    #endif
}

extension WindowGroup {
    /// Windows that each present a value, given as a binding (`SwiftUI.WindowGroup.init(_:id:for:content:)`).
    private init<D: Codable & Hashable, C: View>(_ title: Text?, id: String?, for type: D.Type,
                                                 defaultValue: (() -> D)? = nil,
                                                 content: @escaping (Binding<D?>) -> C)
    where Content == PresentedWindowContent<D, C> {
        self.id = id
        self.title = title
        let box = { (value: Any?) in _WindowValue(value as? D ?? defaultValue?()) }
        let make = { (value: Any?) in
            PresentedWindowContent(value: value as? _WindowValue<D?> ?? box(value), content: content)
        }
        self.content = make(nil)
        valueType = type
        makeBox = box
        makeContent = make
    }

    public init<D: Codable & Hashable, C: View>(id: String? = nil, for type: D.Type,
                                                @ViewBuilder content: @escaping (Binding<D?>) -> C)
    where Content == PresentedWindowContent<D, C> { self.init(nil, id: id, for: type, content: content) }

    public init<D: Codable & Hashable, C: View>(_ title: Text, id: String? = nil, for type: D.Type,
                                                @ViewBuilder content: @escaping (Binding<D?>) -> C)
    where Content == PresentedWindowContent<D, C> { self.init(Optional(title), id: id, for: type, content: content) }

    public init<D: Codable & Hashable, C: View>(
        _ titleKey: LocalizedStringKey, id: String? = nil, for type: D.Type,
        @ViewBuilder content: @escaping (Binding<D?>) -> C
    ) where Content == PresentedWindowContent<D, C> { self.init(Text(titleKey), id: id, for: type, content: content) }

    @_disfavoredOverload
    public init<S: StringProtocol, D: Codable & Hashable, C: View>(
        _ title: S, id: String? = nil, for type: D.Type, @ViewBuilder content: @escaping (Binding<D?>) -> C
    ) where Content == PresentedWindowContent<D, C> { self.init(Text(title), id: id, for: type, content: content) }

    public init<D: Codable & Hashable, C: View>(
        id: String? = nil, for type: D.Type = D.self, @ViewBuilder content: @escaping (Binding<D>) -> C,
        defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C> {
        self.init(nil, id: id, for: type, defaultValue: defaultValue) { value in
            content(Binding(get: { value.wrappedValue ?? defaultValue() }, set: { value.wrappedValue = $0 }))
        }
    }

    public init<D: Codable & Hashable, C: View>(
        _ title: Text, id: String? = nil, for type: D.Type = D.self, @ViewBuilder content: @escaping (Binding<D>) -> C,
        defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C> {
        self.init(Optional(title), id: id, for: type, defaultValue: defaultValue) { value in
            content(Binding(get: { value.wrappedValue ?? defaultValue() }, set: { value.wrappedValue = $0 }))
        }
    }

    public init<D: Codable & Hashable, C: View>(
        _ titleKey: LocalizedStringKey, id: String? = nil, for type: D.Type = D.self,
        @ViewBuilder content: @escaping (Binding<D>) -> C, defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C> {
        self.init(Text(titleKey), id: id, for: type, content: content, defaultValue: defaultValue)
    }

    @_disfavoredOverload
    public init<S: StringProtocol, D: Codable & Hashable, C: View>(
        _ title: S, id: String? = nil, for type: D.Type = D.self,
        @ViewBuilder content: @escaping (Binding<D>) -> C, defaultValue: @escaping () -> D
    ) where Content == PresentedWindowContent<D, C> {
        self.init(Text(title), id: id, for: type, content: content, defaultValue: defaultValue)
    }
}

/// The content of a window that presents a value (`SwiftUI.PresentedWindowContent`).
public struct PresentedWindowContent<Value, Content: View>: _RemoveGlobalActorIsolation, View {
    let value: _WindowValue<Value?>
    let content: (Binding<Value?>) -> Content

    public var body: some View { _WindowValueContent(value: value, content: content) }
}

extension Text {
    /// The characters of the text, without its styles, for the native titles of windows and menus.
    var plainString: String {
        switch storage {
        case .verbatim(let value):
            return value
        case .combined(let lhs, let rhs):
            return lhs.plainString + rhs.plainString
        }
    }
}

#if os(macOS) || os(Windows)
/// Internal wrapper that automatically injects the titlebar and window controls in environments requiring custom chrome.
public struct _WindowChromeRootView<Content: View>: _RemoveGlobalActorIsolation, View {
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
