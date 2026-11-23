import SAGCore

/// An axis or set of axes along which a scroll view can scroll (`SwiftUI.Axis`).
public enum Axis: Int, CaseIterable, Sendable {
    case horizontal
    case vertical

    /// A set of axes (`SwiftUI.Axis.Set`).
    public struct Set: OptionSet, Sendable {
        public let rawValue: Int

        public init(rawValue: Int) {
            self.rawValue = rawValue
        }

        public static let horizontal = Set(rawValue: 1 << 0)
        public static let vertical = Set(rawValue: 1 << 1)
        public static let all: Set = [.horizontal, .vertical]
    }
}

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
