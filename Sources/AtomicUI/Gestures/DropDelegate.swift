import Foundation
import AtomicCore

// MARK: - DropProposal

/// The proposed operation and precision when dropping items (`SwiftUI.DropProposal`).
public struct DropProposal: Sendable, Equatable, Hashable {
    public let operation: DropOperation

    public init(operation: DropOperation) {
        self.operation = operation
    }
}

// MARK: - DropInfo

/// Information about the current state of a drag and drop operation (`SwiftUI.DropInfo`).
public struct DropInfo: Sendable {
    public let location: AtomicCore.CGPoint

    public init(location: AtomicCore.CGPoint) {
        self.location = location
    }
}

// MARK: - DropDelegate Protocol

/// An interface that provides custom behavior during a drag and drop interaction (`SwiftUI.DropDelegate`).
public protocol DropDelegate: AnyObject {
    func dropEntered(info: DropInfo)
    func dropExited(info: DropInfo)
    func dropUpdated(info: DropInfo) -> DropProposal?
    func performDrop(info: DropInfo) -> Bool
    func validateDrop(info: DropInfo) -> Bool
}

extension DropDelegate {
    public func dropEntered(info: DropInfo) {}
    public func dropExited(info: DropInfo) {}
    public func dropUpdated(info: DropInfo) -> DropProposal? { nil }
    public func validateDrop(info: DropInfo) -> Bool { true }
}

// MARK: - View onDrop Extension

extension View {
    /// Defines the destination of a drop operation with a custom delegate (`SwiftUI.View.onDrop`).
    public func onDrop(of supportedContentTypes: [String], isTargeted: Binding<Bool>?, delegate: any DropDelegate) -> some View {
        self
    }
}
