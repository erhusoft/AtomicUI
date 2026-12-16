import AtomicCore

/// A control for presenting a menu of actions (`SwiftUI.Menu`).
public struct Menu<Label: View, Content: View>: View {
    public typealias Body = HStack<TupleView<(Label, Spacer, Content)>>

    public let label: Label
    public let content: Content

    public init(
        @ViewBuilder content: () -> Content,
        @ViewBuilder label: () -> Label
    ) {
        self.content = content()
        self.label = label()
    }

    public init(
        _ titleKey: String,
        @ViewBuilder content: () -> Content
    ) where Label == Text {
        self.label = Text(titleKey)
        self.content = content()
    }

    public var body: HStack<TupleView<(Label, Spacer, Content)>> {
        HStack {
            label
            Spacer()
            content
        }
    }
}
