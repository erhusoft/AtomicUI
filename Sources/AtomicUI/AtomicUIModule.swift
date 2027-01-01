@_exported import AtomicCore
// As SwiftUI does: an app that imports it has AppKit too, which AtomicKit is on the Mac.
@_exported import AtomicKit

#if !os(macOS)
public typealias CGPoint = AtomicCore.CGPoint
public typealias CGFloat = AtomicCore.CGFloat
public typealias CGRect = AtomicCore.CGRect
public typealias CGSize = AtomicCore.CGSize
public typealias CGVector = AtomicCore.CGVector
#if os(Windows)
public typealias NSRect = AtomicKit.NSRect
public typealias NSSize = AtomicKit.NSSize
public typealias NSPoint = AtomicKit.NSPoint
#endif
#endif

/// Module marker for AtomicUI, the UI layer built on AtomicCore.
public enum AtomicUIModule {
    /// The AtomicCore module this layer depends on.
    public static let core = "AtomicCore"
}


