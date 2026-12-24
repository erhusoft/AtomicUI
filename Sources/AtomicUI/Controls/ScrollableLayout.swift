import Foundation
import struct AtomicGraphics.CGPoint
import AtomicCore

// MARK: - _ScrollableContentProvider

/// Provider for scrollable content metrics (`SwiftUI._ScrollableContentProvider`).
public protocol _ScrollableContentProvider {
    var contentOffset: AtomicGraphics.CGPoint.PlatformValue { get }
}

// MARK: - _ScrollViewGestureProvider

/// Provider for scroll view gesture configuration (`SwiftUI._ScrollViewGestureProvider`).
public protocol _ScrollViewGestureProvider {
    var allowsSimultaneousScrolling: Bool { get }
}

// MARK: - _ScrollableLayoutProxy & _ScrollableLayoutItem

/// Layout item within a scrollable layout (`SwiftUI._ScrollableLayoutItem`).
public struct _ScrollableLayoutItem: Sendable {
    public init() {}
}

/// Proxy passed to perform custom scrollable layouts (`SwiftUI._ScrollableLayoutProxy`).
public struct _ScrollableLayoutProxy: Sendable {
    public init() {}
}

// MARK: - _ScrollableLayout Protocol

/// A custom layout engine for scrollable views (`SwiftUI._ScrollableLayout`).
public protocol _ScrollableLayout {
    func layout(item: _ScrollableLayoutItem, proxy: _ScrollableLayoutProxy)
}

// MARK: - _ScrollableLayoutView

/// A view configured with a scrollable layout engine (`SwiftUI._ScrollableLayoutView`).
public struct _ScrollableLayoutView<Content: View>: _RemoveGlobalActorIsolation, View {
    public let content: Content

    public init(@ViewBuilder content: () -> Content) {
        self.content = content()
    }

    public var body: some View {
        content
    }
}
