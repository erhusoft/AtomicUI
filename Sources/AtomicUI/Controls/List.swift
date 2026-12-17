import AtomicCore

/// A container that presents rows of data arranged in a single column (`SwiftUI.List`).
public struct List<Content: View>: View {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    /// A scrolling column of rows from the top, aligned to the leading edge.
    public var body: ScrollView<_ListRows<Content>> {
        ScrollView(.vertical) {
            _ListRows(content: content)
        }
    }
}

/// The rows of a list, which take its whole width.
public struct _ListRows<Content: View>: View {
    let content: Content

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            content
        }
        .padding(10)
        .frame(maxWidth: .infinity, alignment: .leading)
    }
}
