import AtomicCore

/// A view that displays a root view and enables you to present additional views over the root view (`SwiftUI.NavigationStack`).
public struct NavigationStack<Root: View>: View {
    public typealias Body = Root

    public let root: Root

    public init(@ViewBuilder root: () -> Root) {
        self.root = root()
    }

    public var body: Root {
        root
    }
}

/// A view that controls a navigation presentation (`SwiftUI.NavigationLink`).
public struct NavigationLink<Label: View, Destination: View>: View {
    public typealias Body = Button<Label>

    private let destination: Destination
    private let label: Label

    public init(
        destination: Destination,
        @ViewBuilder label: () -> Label
    ) {
        self.destination = destination
        self.label = label()
    }

    public init(
        _ titleKey: String,
        destination: Destination
    ) where Label == Text {
        self.destination = destination
        self.label = Text(titleKey)
    }

    public var body: Button<Label> {
        Button(action: {
            // In full stack, this pushes destination to NavigationPath / Environment
        }) {
            label
        }
    }
}
