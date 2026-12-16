import AtomicCore

/// A container for grouping controls used for data entry, such as in settings or inspectors (`SwiftUI.Form`).
public struct Form<Content: View>: View {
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
