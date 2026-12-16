import AtomicCore

/// A scrollable view (`SwiftUI.ScrollView`).
public struct ScrollView<Content: View>: View {
    public typealias Body = Content

    public let axes: Axis.Set
    public let showsIndicators: Bool
    public let content: Content

    public init(
        _ axes: Axis.Set = .vertical,
        showsIndicators: Bool = true,
        @ViewBuilder content: () -> Content
    ) {
        self.axes = axes
        self.showsIndicators = showsIndicators
        self.content = content()
    }

    public var body: Content {
        content
    }
}
