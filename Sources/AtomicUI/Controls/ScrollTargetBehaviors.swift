import Foundation
#if canImport(CoreGraphics)
import CoreGraphics
#elseif canImport(WinCoreGraphics)
import WinCoreGraphics
#endif
import AtomicCore

/// Properties that customize the mechanics of scrolling with a target behavior.
public struct ScrollTargetBehaviorProperties: Equatable, Sendable {
    public var limitsScrolls: Bool

    public init(limitsScrolls: Bool = false) {
        self.limitsScrolls = limitsScrolls
    }

    public static func == (a: ScrollTargetBehaviorProperties, b: ScrollTargetBehaviorProperties) -> Bool {
        a.limitsScrolls == b.limitsScrolls
    }
}

/// Context passed to compute properties of a scroll target behavior.
public struct ScrollTargetBehaviorPropertiesContext {
    public var environment: EnvironmentValues
    public var axes: Axis.Set

    public init(environment: EnvironmentValues = EnvironmentValues(), axes: Axis.Set = [.vertical]) {
        self.environment = environment
        self.axes = axes
    }
}

/// Internal context when updating environment values for scroll target behaviors.
public struct _ScrollTargetBehaviorEnvironmentContext {
    public init() {}
}

/// Context providing information about the current scrolling geometry and environment.
@dynamicMemberLookup
public struct ScrollTargetBehaviorContext {
    public var originalTarget: ScrollTarget
    public var velocity: CGVector
    public var contentSize: CGSize
    public var containerSize: CGSize
    public var axes: Axis.Set
    private var environment: EnvironmentValues

    public init(
        originalTarget: ScrollTarget = ScrollTarget(),
        velocity: CGVector = .zero,
        contentSize: CGSize = .zero,
        containerSize: CGSize = .zero,
        axes: Axis.Set = [.vertical],
        environment: EnvironmentValues = EnvironmentValues()
    ) {
        self.originalTarget = originalTarget
        self.velocity = velocity
        self.contentSize = contentSize
        self.containerSize = containerSize
        self.axes = axes
        self.environment = environment
    }

    public subscript<T>(dynamicMember keyPath: KeyPath<EnvironmentValues, T>) -> T {
        environment[keyPath: keyPath]
    }
}

/// A protocol that defines scroll deceleration and target alignment behavior.
public protocol ScrollTargetBehavior {
    typealias TargetContext = ScrollTargetBehaviorContext
    typealias Properties = ScrollTargetBehaviorProperties
    typealias PropertiesContext = ScrollTargetBehaviorPropertiesContext

    /// Calculates and updates the final resting scroll position.
    func updateTarget(_ target: inout ScrollTarget, context: Self.TargetContext)

    /// Computes properties governing scroll limits for this behavior.
    func properties(context: Self.PropertiesContext) -> Self.Properties

    /// Customizes environment values for this target behavior.
    func _updateEnvironment(_ env: inout EnvironmentValues, context: _ScrollTargetBehaviorEnvironmentContext)
}

extension ScrollTargetBehavior {
    public func properties(context: Self.PropertiesContext) -> Self.Properties {
        ScrollTargetBehaviorProperties()
    }

    public func _updateEnvironment(_ env: inout EnvironmentValues, context: _ScrollTargetBehaviorEnvironmentContext) {
        // Default no-op
    }
}

/// A scroll target behavior that aligns scrolling with page boundaries.
public struct PagingScrollTargetBehavior: ScrollTargetBehavior {
    public init() {}

    public func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) {
        let pageSize = context.containerSize
        if context.axes.contains(.horizontal), pageSize.width > 0 {
            let page = (target.rect.origin.x / pageSize.width).rounded()
            target.rect.origin.x = page * pageSize.width
        }
        if context.axes.contains(.vertical), pageSize.height > 0 {
            let page = (target.rect.origin.y / pageSize.height).rounded()
            target.rect.origin.y = page * pageSize.height
        }
    }
}

extension ScrollTargetBehavior where Self == PagingScrollTargetBehavior {
    /// A scroll target behavior that snaps scroll content to pages.
    public static var paging: PagingScrollTargetBehavior {
        PagingScrollTargetBehavior()
    }
}

/// A scroll target behavior that snaps to layout-aligned views.
public struct ViewAlignedScrollTargetBehavior: ScrollTargetBehavior {
    public struct LimitBehavior: Equatable, Sendable {
        private enum Kind: Equatable, Sendable {
            case automatic
            case always
            case alwaysByFew
            case alwaysByOne
            case never
        }

        private let kind: Kind

        private init(kind: Kind) {
            self.kind = kind
        }

        public static let automatic: LimitBehavior = LimitBehavior(kind: .automatic)
        public static let always: LimitBehavior = LimitBehavior(kind: .always)
        public static let alwaysByFew: LimitBehavior = LimitBehavior(kind: .alwaysByFew)
        public static let alwaysByOne: LimitBehavior = LimitBehavior(kind: .alwaysByOne)
        public static let never: LimitBehavior = LimitBehavior(kind: .never)

        public static func == (a: LimitBehavior, b: LimitBehavior) -> Bool {
            a.kind == b.kind
        }
    }

    public var limitBehavior: LimitBehavior

    public init(limitBehavior: LimitBehavior = .automatic) {
        self.limitBehavior = limitBehavior
    }

    public func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) {
        // In view aligned scrolling, target retains alignment or clamps according to limits
    }
}

extension ScrollTargetBehavior where Self == ViewAlignedScrollTargetBehavior {
    /// A scroll target behavior that aligns to nearest child views.
    public static var viewAligned: ViewAlignedScrollTargetBehavior {
        ViewAlignedScrollTargetBehavior()
    }

    /// A scroll target behavior aligning to views with an explicit limit behavior.
    public static func viewAligned(limitBehavior: ViewAlignedScrollTargetBehavior.LimitBehavior) -> ViewAlignedScrollTargetBehavior {
        ViewAlignedScrollTargetBehavior(limitBehavior: limitBehavior)
    }
}

/// A type-erased scroll target behavior.
@frozen
public struct AnyScrollTargetBehavior: ScrollTargetBehavior, @unchecked Sendable {
    public var base: any ScrollTargetBehavior

    @inlinable
    public init(_ base: some ScrollTargetBehavior) {
        self.base = base
    }

    @inlinable
    public func updateTarget(_ target: inout ScrollTarget, context: ScrollTargetBehaviorContext) {
        base.updateTarget(&target, context: context)
    }

    @inlinable
    public func properties(context: ScrollTargetBehaviorPropertiesContext) -> ScrollTargetBehaviorProperties {
        base.properties(context: context)
    }

    @inlinable
    public func _updateEnvironment(_ env: inout EnvironmentValues, context: _ScrollTargetBehaviorEnvironmentContext) {
        base._updateEnvironment(&env, context: context)
    }
}

private struct ScrollTargetBehaviorKey: EnvironmentKey {
    static let defaultValue: AnyScrollTargetBehavior? = nil
}

extension EnvironmentValues {
    /// The current scroll target behavior applied in the environment.
    public var scrollTargetBehavior: AnyScrollTargetBehavior? {
        get { self[ScrollTargetBehaviorKey.self] }
        set { self[ScrollTargetBehaviorKey.self] = newValue }
    }
}

extension View {
    /// Sets the scroll target behavior for scroll views within this hierarchy.
    public func scrollTargetBehavior(_ behavior: some ScrollTargetBehavior) -> some View {
        environment(\.scrollTargetBehavior, AnyScrollTargetBehavior(behavior))
    }
}
