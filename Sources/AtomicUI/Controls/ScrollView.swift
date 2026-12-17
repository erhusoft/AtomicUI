import AtomicCore

/// A scrollable view (`SwiftUI.ScrollView`).
public struct ScrollView<Content: View>: View {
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

    /// How far the content has been scrolled.
    @State private var offset = LayoutPoint(x: 0, y: 0)

    public var body: some View {
        stacked._scrollable(axes, showsIndicators: showsIndicators, offset: offset) { offset = $0 }
    }

    /// Several views side by side are laid out along the axis that scrolls.
    @ViewBuilder private var stacked: some View {
        if axes == .horizontal {
            HStack { content }
        } else {
            VStack { content }
        }
    }
}
