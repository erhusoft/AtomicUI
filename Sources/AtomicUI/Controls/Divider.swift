import AtomicCore

/// A visual element that can be used to separate other content (`SwiftUI.Divider`).
public struct Divider: View {
    public typealias Body = ModifiedContent<Color, _FrameLayout>

    public init() {}

    public var body: ModifiedContent<Color, _FrameLayout> {
        // Translucent, so that it shows on light and dark alike.
        Color(white: 0.5, opacity: 0.3)
            .frame(height: 1)
    }
}
