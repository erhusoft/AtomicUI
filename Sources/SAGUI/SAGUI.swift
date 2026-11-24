@_exported import SAGCore

#if !canImport(Darwin)
public typealias CGPoint = SAGCore.CGPoint
public typealias CGFloat = SAGCore.CGFloat
public typealias CGRect = SAGCore.CGRect
public typealias CGSize = SAGCore.CGSize
public typealias CGVector = SAGCore.CGVector
#endif

/// Module marker for SAGUI, the UI layer built on SAGCore [DISENO-SAGUI.md §1].
public enum SAGUI {
    /// The SAGCore module this layer depends on.
    public static let core = "SAGCore"
}


