import SAGCore

/// A scene that presents a group of identically structured windows (`SwiftUI.WindowGroup`).
public struct WindowGroup<Content: View>: Scene {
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
}
