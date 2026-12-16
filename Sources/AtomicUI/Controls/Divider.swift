import AtomicCore

/// A visual element that can be used to separate other content (`SwiftUI.Divider`).
public struct Divider: View {
    public typealias Body = ModifiedContent<Color, _FrameLayout>

    public init() {}

    public var body: ModifiedContent<Color, _FrameLayout> {
        Color(white: 0.85)
            .frame(height: 1)
    }
}
