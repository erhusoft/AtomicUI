#if os(macOS)
import AppKit
import AtomicCore

extension AppKit.NSAnimationContext {
    /// Moves what `changes` sets of the views of AppKit with an animation of the views here
    /// (`AppKit.NSAnimationContext.animate(_:changes:completion:)`).
    ///
    /// AppKit follows curves only: a spring moves as the one that slows down at the end, for as long as it takes.
    public static func animate(_ animation: AtomicCore.Animation, changes: () -> Void, completion: (() -> Void)? = nil) {
        nonisolated(unsafe) let completion = completion
        runAnimationGroup({ context in
            context.duration = animation.duration
            context.timingFunction = animation.timingFunction
            context.allowsImplicitAnimation = true
            changes()
        }, completionHandler: { completion?() })
    }
}

private extension AtomicCore.Animation {
    var timingFunction: CAMediaTimingFunction {
        switch curve {
        case .linear: CAMediaTimingFunction(name: .linear)
        case .easeIn: CAMediaTimingFunction(name: .easeIn)
        case .easeInOut: CAMediaTimingFunction(name: .easeInEaseOut)
        case let .timingCurve(x1, y1, x2, y2): CAMediaTimingFunction(controlPoints: Float(x1), Float(y1), Float(x2), Float(y2))
        case .speed(let animation, _), .delay(let animation, _), .repeated(let animation, _, _),
             .logicallyComplete(let animation, _): animation.timingFunction
        default: CAMediaTimingFunction(name: .easeOut)
        }
    }
}
#endif
