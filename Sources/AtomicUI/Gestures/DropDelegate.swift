import Foundation
import AtomicCore
#if canImport(UniformTypeIdentifiers) && canImport(AppKit)
import AppKit
import UniformTypeIdentifiers
#endif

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
public struct DropInfo: @unchecked Sendable {
    public let location: AtomicCore.CGPoint

    #if canImport(UniformTypeIdentifiers) && canImport(AppKit)
    /// The item providers of what is dragged.
    let providers: [NSItemProvider]

    public init(location: AtomicCore.CGPoint) {
        self.init(location: location, providers: [])
    }

    init(location: AtomicCore.CGPoint, providers: [NSItemProvider]) {
        self.location = location
        self.providers = providers
    }

    /// Whether what is dragged has an item of one of `contentTypes`.
    public func hasItemsConforming(to contentTypes: [UTType]) -> Bool {
        !itemProviders(for: contentTypes).isEmpty
    }

    /// The item providers of what is dragged that have an item of one of `contentTypes`.
    public func itemProviders(for contentTypes: [UTType]) -> [NSItemProvider] {
        providers.filter { provider in contentTypes.contains { provider.hasItemConformingToTypeIdentifier($0.identifier) } }
    }
    #else
    public init(location: AtomicCore.CGPoint) {
        self.location = location
    }
    #endif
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
