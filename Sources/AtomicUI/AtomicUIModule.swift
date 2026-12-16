@_exported import AtomicCore

#if !canImport(Darwin)
#if canImport(WinAppKit)
import WinAppKit
#endif
public typealias CGPoint = AtomicCore.CGPoint
public typealias CGFloat = AtomicCore.CGFloat
public typealias CGRect = AtomicCore.CGRect
public typealias CGSize = AtomicCore.CGSize
public typealias CGVector = AtomicCore.CGVector
#if canImport(WinAppKit)
public typealias NSRect = WinAppKit.NSRect
public typealias NSSize = WinAppKit.NSSize
public typealias NSPoint = WinAppKit.NSPoint
#endif
#endif

/// Module marker for AtomicUI, the UI layer built on AtomicCore.
public enum AtomicUIModule {
    /// The AtomicCore module this layer depends on.
    public static let core = "AtomicCore"
}


