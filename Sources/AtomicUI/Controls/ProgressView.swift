import AtomicCore

/// A view that shows the progress of a task over time (`SwiftUI.ProgressView`).
public struct ProgressView<Label: View>: View {
    @Environment(\.progressViewStyle) private var progressViewStyle: any ProgressViewStyle
    public let value: Double?
    public let total: Double
    private let label: Label

    public init(
        value: Double? = nil,
        total: Double = 1.0,
        @ViewBuilder label: () -> Label
    ) {
        self.value = value
        self.total = max(total, 0.0001)
        self.label = label()
    }

    public init(
        value: Double? = nil,
        total: Double = 1.0
    ) where Label == EmptyView {
        self.value = value
        self.total = max(total, 0.0001)
        self.label = EmptyView()
    }

    public init(_ titleKey: String, value: Double? = nil, total: Double = 1.0) where Label == Text {
        self.value = value
        self.total = max(total, 0.0001)
        self.label = Text(titleKey)
    }

    public var fractionCompleted: Double? {
        guard let value = value else { return nil }
        return min(max(value / total, 0.0), 1.0)
    }

    public var body: some View {
        let config = ProgressViewStyleConfiguration(
            fractionCompleted: fractionCompleted,
            label: ProgressViewStyleConfiguration.Label(label),
            currentValueLabel: nil
        )
        return AnyView(progressViewStyle.makeBody(configuration: config))
    }
}

private extension ProgressViewStyle {
    func makeBody(configuration: ProgressViewStyleConfiguration) -> AnyView {
        let erased = (self as any ProgressViewStyle)
        func open<S: ProgressViewStyle>(_ style: S) -> AnyView {
            AnyView(style.makeBody(configuration: configuration))
        }
        return _openExistential(erased, do: open)
    }
}
