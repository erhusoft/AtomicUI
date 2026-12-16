import AtomicCore

/// A container that presents rows of data arranged in a single column (`SwiftUI.List`).
public struct List<Content: View>: View {
    public typealias Body = ScrollView<VStack<Content>>

    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: ScrollView<VStack<Content>> {
        ScrollView(.vertical) {
            VStack {
                content
            }
        }
    }
}
