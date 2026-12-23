/// A preview for the canvas of Xcode (`SwiftUI.Preview(_:body:)`). The canvas only shows those of the system's SwiftUI, so
/// that it makes nothing: code that has previews compiles as it is.
@freestanding(declaration)
public macro Preview(_ name: String? = nil, @ViewBuilder body: @escaping @MainActor () -> any View)
    = #externalMacro(module: "AtomicMacros", type: "NothingMacro")

/// A preview with traits (`SwiftUI.Preview(_:traits:_:body:)`). It makes nothing either.
@freestanding(declaration)
public macro Preview(_ name: String? = nil, traits: PreviewTrait<Preview.ViewTraits>,
                     _ additionalTraits: PreviewTrait<Preview.ViewTraits>..., @ViewBuilder body: @escaping @MainActor () -> any View)
    = #externalMacro(module: "AtomicMacros", type: "NothingMacro")

/// Lets a preview have dynamic properties of its own (`SwiftUI.Previewable()`).
@attached(peer)
public macro Previewable() = #externalMacro(module: "AtomicMacros", type: "NothingMacro")

/// What `#Preview` makes in Xcode (`DeveloperToolsSupport.Preview`).
public struct Preview {
    /// The traits of the previews of views.
    public enum ViewTraits {}
}

/// How a preview is shown (`DeveloperToolsSupport.PreviewTrait`).
public struct PreviewTrait<T>: Sendable {
    init() {}
}

extension PreviewTrait where T == Preview.ViewTraits {
    public static var defaultLayout: Self { Self() }
    public static var sizeThatFitsLayout: Self { Self() }
    public static var portrait: Self { Self() }
    public static var portraitUpsideDown: Self { Self() }
    public static var landscapeLeft: Self { Self() }
    public static var landscapeRight: Self { Self() }

    public static func fixedLayout(width: CGFloat, height: CGFloat) -> Self { Self() }
    /// The environment and data that `modifier` gives to the preview.
    public static func modifier(_ modifier: some PreviewModifier) -> Self { Self() }
}
