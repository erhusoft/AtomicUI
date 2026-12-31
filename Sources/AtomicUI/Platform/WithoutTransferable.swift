// What the apps use of opened addresses and AppKit, for the systems without them.
#if !canImport(Darwin)
import AtomicGraphics
import AtomicKit
@_spi(Host) import AtomicRender
@_spi(Host) import AtomicCore
import Foundation
#if os(Windows)
import Observation
#endif

// MARK: - Opening addresses

nonisolated extension View {
    /// Registers a handler to receive URLs opened by the application on Windows (`SwiftUI.View.onOpenURL(perform:)`).
    public func onOpenURL(perform action: @escaping (URL) -> Void) -> some View {
        modifier(_WindowsOpenURLModifier(action: action))
    }
}

@MainActor enum _WindowsOpenURLRegistry {
    private static var handlers: [UUID: (URL) -> Void] = [:]
    private static var pendingLaunchURLs: [URL] = {
        CommandLine.arguments.dropFirst().compactMap { arg -> URL? in
            guard arg.contains("://"), let url = URL(string: arg), url.scheme != nil else { return nil }
            return url
        }
    }()

    static func register(id: UUID, action: @escaping (URL) -> Void) {
        handlers[id] = action
        if !pendingLaunchURLs.isEmpty {
            let urls = pendingLaunchURLs
            pendingLaunchURLs = []
            for url in urls { action(url) }
        }
    }

    static func unregister(id: UUID) {
        handlers[id] = nil
    }

    static func deliver(_ url: URL) {
        if handlers.isEmpty {
            pendingLaunchURLs.append(url)
        } else {
            for handler in handlers.values { handler(url) }
        }
    }
}

private struct _WindowsOpenURLModifier: _RemoveGlobalActorIsolation, ViewModifier {
    let action: (URL) -> Void
    @State private var token = UUID()

    func body(content: Content) -> some View {
        let id = token
        nonisolated(unsafe) let handler = action
        return content
            .onAppear {
                MainActor.assumeIsolated { _WindowsOpenURLRegistry.register(id: id, action: handler) }
            }
            .onDisappear {
                MainActor.assumeIsolated { _WindowsOpenURLRegistry.unregister(id: id) }
            }
    }
}

// MARK: - Colors and images of AtomicKit

extension Color {
    /// The color of AtomicKit, in the light and in the dark (`SwiftUI.Color.init(nsColor:)`).
    public init(nsColor: AtomicKit.NSColor) {
        func gray(_ light: Double, _ lightAlpha: Double, _ dark: Double, _ darkAlpha: Double) -> Color {
            Color(_light: Color(white: light / 255, opacity: lightAlpha), dark: Color(white: dark / 255, opacity: darkAlpha))
        }
        self = switch nsColor {
        case .windowBackgroundColor: gray(246, 1, 40, 1)
        case .controlBackgroundColor: gray(255, 1, 30, 1)
        case .separatorColor: gray(0, 0.1, 255, 0.1)
        case .labelColor: .primary
        case .secondaryLabelColor: .secondary
        case .controlAccentColor: .accentColor
        default: Color(red: nsColor.redComponent, green: nsColor.greenComponent, blue: nsColor.blueComponent,
                       opacity: nsColor.alphaComponent)
        }
    }

    /// The color called `name` in the asset catalog of `bundle` (`SwiftUI.Color.init(_:bundle:)`): its own for dark
    /// views, when it has one, or the color of the system it stands for. One that is not found is clear, as SwiftUI
    /// gives it.
    public init(_ name: String, bundle: Bundle? = nil) {
        guard let found = AssetCatalogs.color(named: name, bundle: bundle?.bundlePath) else {
            self = .clear
            return
        }
        if let system = found.systemName {
            self = Self.catalogSystemColors[system] ?? .black
            return
        }
        func color(_ given: RenderColor) -> Color {
            Color(red: given.red, green: given.green, blue: given.blue, opacity: given.alpha)
        }
        self = found.dark.map { Color(_light: color(found.light), dark: color($0)) } ?? color(found.light)
    }

    /// The colors of the system an asset catalog may stand for, by the names it gives them.
    private static let catalogSystemColors: [String: Color] = {
        func gray(_ light: Double, _ lightAlpha: Double, _ dark: Double, _ darkAlpha: Double) -> Color {
            Color(_light: Color(white: light / 255, opacity: lightAlpha / 255),
                  dark: Color(white: dark / 255, opacity: darkAlpha / 255))
        }
        return [
            "systemRedColor": .red, "systemOrangeColor": .orange, "systemYellowColor": .yellow,
            "systemGreenColor": .green, "systemMintColor": .mint, "systemTealColor": .teal, "systemCyanColor": .cyan,
            "systemBlueColor": .blue, "systemIndigoColor": .indigo, "systemPurpleColor": .purple,
            "systemPinkColor": .pink, "systemBrownColor": .brown, "systemGrayColor": .gray,
            "labelColor": .primary, "secondaryLabelColor": .secondary,
            "tertiaryLabelColor": gray(0, 66, 255, 63), "quaternaryLabelColor": gray(0, 25, 255, 25),
            "textColor": gray(0, 255, 255, 255), "controlTextColor": gray(0, 216, 255, 216),
            "controlAccentColor": .accentColor, "separatorColor": gray(0, 25, 255, 25),
            "windowBackgroundColor": gray(246, 255, 40, 255), "controlBackgroundColor": gray(255, 255, 30, 255),
            "textBackgroundColor": gray(255, 255, 30, 255),
            "linkColor": Color(_light: Color(red: 0, green: 0.4078, blue: 0.8549), dark: Color(red: 0.2549, green: 0.6118, blue: 1)),
            "blackColor": .black, "whiteColor": .white, "clearColor": .clear,
        ]
    }()
}

extension Image {
    /// The image of AtomicKit, at its size (`SwiftUI.Image.init(nsImage:)`). One that is a template is drawn in the
    /// foreground color, and its description is said to the assistive technologies.
    public init(nsImage: AtomicKit.NSImage) {
        nonisolated(unsafe) let nsImage = nsImage
        self.init(_loaded: MainActor.assumeIsolated { WindowsNSImages.image(for: nsImage) })
        label = nsImage.accessibilityDescription.map { Text(verbatim: $0) }
    }
}
#endif
