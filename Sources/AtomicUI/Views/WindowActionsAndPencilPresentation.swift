import Foundation
import struct AtomicGraphics.CGPoint
import AtomicCore

// MARK: - OpenSettingsAction, OpenWindowAction, PushWindowAction, RefreshAction
/// An action that opens the app settings (`SwiftUI.OpenSettingsAction`).
public struct OpenSettingsAction: Sendable {
    private let action: @Sendable () -> Void

    public init(action: @escaping @Sendable () -> Void = {}) {
        self.action = action
    }

    public func callAsFunction() {
        action()
    }
}

/// An action that opens a new window (`SwiftUI.OpenWindowAction`).
public struct OpenWindowAction: Sendable {
    private let action: @Sendable (String?) -> Void

    public init(action: @escaping @Sendable (String?) -> Void = { _ in }) {
        self.action = action
    }

    public func callAsFunction(id: String? = nil) {
        action(id)
    }
}

/// An action that pushes a new window onto the presentation stack (`SwiftUI.PushWindowAction`).
public struct PushWindowAction: Sendable {
    private let action: @Sendable (String?) -> Void

    public init(action: @escaping @Sendable (String?) -> Void = { _ in }) {
        self.action = action
    }

    public func callAsFunction(id: String? = nil) {
        action(id)
    }
}

/// An action that initiates a refresh operation (`SwiftUI.RefreshAction`).
///
/// `.refreshable` puts one in the environment, as `\.refresh`, for the views within to run when their content should be
/// loaded again.
public struct RefreshAction: Sendable {
    private let action: @Sendable () async -> Void

    public init(action: @escaping @Sendable () async -> Void = {}) {
        self.action = action
    }

    /// Runs the refresh and returns when it is done.
    public func callAsFunction() async {
        await action()
    }
}

private struct RefreshKey: EnvironmentKey {
    static let defaultValue: RefreshAction? = nil
}

extension EnvironmentValues {
    /// The refresh action that `.refreshable` gave the views within, or `nil` (`SwiftUI.EnvironmentValues.refresh`).
    public var refresh: RefreshAction? {
        get { self[RefreshKey.self] }
        set { self[RefreshKey.self] = newValue }
    }
}

extension View {
    /// Gives the views within a refresh action that runs `action` (`SwiftUI.View.refreshable(action:)`).
    public func refreshable(action: @escaping @Sendable () async -> Void) -> some View {
        environment(\.refresh, RefreshAction(action: action))
    }
}

// MARK: - OrnamentAttachmentAnchor and PresentedWindowContent
/// The attachment anchor for window ornaments (`SwiftUI.OrnamentAttachmentAnchor`).
public struct OrnamentAttachmentAnchor: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let topLeading = OrnamentAttachmentAnchor(rawValue: 1)
    public static let top = OrnamentAttachmentAnchor(rawValue: 2)
    public static let topTrailing = OrnamentAttachmentAnchor(rawValue: 3)
    public static let leading = OrnamentAttachmentAnchor(rawValue: 4)
    public static let center = OrnamentAttachmentAnchor(rawValue: 5)
    public static let trailing = OrnamentAttachmentAnchor(rawValue: 6)
    public static let bottomLeading = OrnamentAttachmentAnchor(rawValue: 7)
    public static let bottom = OrnamentAttachmentAnchor(rawValue: 8)
    public static let bottomTrailing = OrnamentAttachmentAnchor(rawValue: 9)
}

/// Content identifying a presented window (`SwiftUI.PresentedWindowContent`).
public struct PresentedWindowContent: Sendable, Hashable {
    public var id: String

    public init(id: String) {
        self.id = id
    }
}

// MARK: - OutlineGroup and OutlineSubgroupChildren
/// A structure that computes views on demand from an underlying collection of tree-structured data (`SwiftUI.OutlineGroup`).
public struct OutlineGroup<Data: RandomAccessCollection, ID: Hashable, RowContent: View>: View {
    public var data: Data
    public var childrenKeyPath: KeyPath<Data.Element, [Data.Element]?>
    public var rowContent: (Data.Element) -> RowContent

    public init(
        _ data: Data,
        id: KeyPath<Data.Element, ID>,
        children: KeyPath<Data.Element, [Data.Element]?>,
        @ViewBuilder content: @escaping (Data.Element) -> RowContent
    ) {
        self.data = data
        self.childrenKeyPath = children
        self.rowContent = content
    }

    public var body: AnyView {
        let childrenKeyPath = self.childrenKeyPath
        let rowContent = self.rowContent
        return AnyView(
            VStack(spacing: 8) {
                ForEach(Array(data.enumerated()), id: \.offset) { _, item in
                    if let children = item[keyPath: childrenKeyPath] {
                        DisclosureGroup {
                            _OutlineSubtree(items: children, childrenKeyPath: childrenKeyPath, rowContent: rowContent)
                        } label: {
                            rowContent(item)
                        }
                    } else {
                        rowContent(item)
                    }
                }
            }
        )
    }
}

private struct _OutlineSubtree<Element, RowContent: View>: View {
    let items: [Element]
    let childrenKeyPath: KeyPath<Element, [Element]?>
    let rowContent: (Element) -> RowContent

    var body: AnyView {
        let childrenKeyPath = self.childrenKeyPath
        let rowContent = self.rowContent
        return AnyView(
            VStack(spacing: 8) {
                ForEach(Array(items.enumerated()), id: \.offset) { _, item in
                    if let children = item[keyPath: childrenKeyPath] {
                        DisclosureGroup {
                            _OutlineSubtree(items: children, childrenKeyPath: childrenKeyPath, rowContent: rowContent)
                        } label: {
                            rowContent(item)
                        }
                    } else {
                        rowContent(item)
                    }
                }
            }
        )
    }
}

public extension OutlineGroup where ID == Data.Element.ID, Data.Element: Identifiable {
    init(
        _ data: Data,
        children: KeyPath<Data.Element, [Data.Element]?>,
        @ViewBuilder content: @escaping (Data.Element) -> RowContent
    ) {
        self.data = data
        self.childrenKeyPath = children
        self.rowContent = content
    }
}

/// Subgroup children for an outline group (`SwiftUI.OutlineSubgroupChildren`).
public struct OutlineSubgroupChildren: Sendable, Hashable {
    public init() {}
}

// MARK: - PalettePickerStyle, PaletteSelectionEffect, PopUpButtonPickerStyle
/// A picker style that presents options in a palette (`SwiftUI.PalettePickerStyle`).
public struct PalettePickerStyle: PickerStyle {
    public init() {}
}

/// Selection effect for a palette picker (`SwiftUI.PaletteSelectionEffect`).
public struct PaletteSelectionEffect: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = PaletteSelectionEffect(rawValue: 0)
    public static let custom = PaletteSelectionEffect(rawValue: 1)
}

/// A picker style that uses a pop-up button (`SwiftUI.PopUpButtonPickerStyle`).
public struct PopUpButtonPickerStyle: PickerStyle {
    public init() {}
}

// MARK: - PasteButton
/// A button that pastes items from the clipboard (`SwiftUI.PasteButton`).
public struct PasteButton: View {
    public var supportedContentTypes: [String]
    public var payloadAction: ([Any]) -> Void

    public init(supportedContentTypes: [String], payloadAction: @escaping ([Any]) -> Void) {
        self.supportedContentTypes = supportedContentTypes
        self.payloadAction = payloadAction
    }

    public init<T>(payloadType: T.Type, onPaste: @escaping ([T]) -> Void) {
        self.supportedContentTypes = [String(describing: payloadType)]
        self.payloadAction = { items in
            onPaste(items.compactMap { $0 as? T })
        }
    }

    public var body: some View {
        Button(action: {
            payloadAction([])
        }) {
            Label("Paste", systemImage: "doc.on.clipboard")
        }
    }
}

// MARK: - Pencil Types
/// The value of a double-tap gesture from an Apple Pencil (`SwiftUI.PencilDoubleTapGestureValue`).
public struct PencilDoubleTapGestureValue: Sendable, Hashable {
    public init() {}
}

/// The pose of an Apple Pencil hovering above the screen (`SwiftUI.PencilHoverPose`).
public struct PencilHoverPose: Sendable, Hashable {
    private var graphicsLocation: AtomicGraphics.CGPoint
    public var altitude: Double
    public var azimuth: Double

    public var location: AtomicGraphics.CGPoint.PlatformValue {
        get { graphicsLocation.platformValue }
        set { graphicsLocation = .init(platformValue: newValue) }
    }

    public init(location: AtomicGraphics.CGPoint.PlatformValue = .zero,
                altitude: Double = 0.0, azimuth: Double = 0.0) {
        graphicsLocation = .init(platformValue: location)
        self.altitude = altitude
        self.azimuth = azimuth
    }
}

/// The preferred action configured for an Apple Pencil (`SwiftUI.PencilPreferredAction`).
public enum PencilPreferredAction: Sendable, Hashable {
    case ignore
    case switchEraser
    case switchPrevious
    case showColorPalette
    case showInkAttributes
    case showContextualPalette
}

/// The value of a squeeze gesture from an Apple Pencil (`SwiftUI.PencilSqueezeGestureValue`).
public struct PencilSqueezeGestureValue: Sendable, Hashable {
    public var phase: PencilSqueezeGesturePhase

    public init(phase: PencilSqueezeGesturePhase = .began) {
        self.phase = phase
    }
}

// MARK: - PlaceholderTextShapeStyle and PointerStyle
/// A shape style representing placeholder text (`SwiftUI.PlaceholderTextShapeStyle`).
public struct PlaceholderTextShapeStyle: ShapeStyle, Sendable {
    public init() {}
}

/// The visual style of a pointer (`SwiftUI.PointerStyle`).
public struct PointerStyle: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let `default` = PointerStyle(rawValue: 0)
    public static let horizontalText = PointerStyle(rawValue: 1)
    public static let verticalText = PointerStyle(rawValue: 2)
    public static let crosshair = PointerStyle(rawValue: 3)
}

// MARK: - PresentationAdaptation, BackgroundInteraction, and ContentInteraction
/// Adaptation rules for presentations (`SwiftUI.PresentationAdaptation`).
public struct PresentationAdaptation: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = PresentationAdaptation(rawValue: 0)
    public static let none = PresentationAdaptation(rawValue: 1)
    public static let popover = PresentationAdaptation(rawValue: 2)
    public static let sheet = PresentationAdaptation(rawValue: 3)
    public static let fullScreenCover = PresentationAdaptation(rawValue: 4)
}

/// Interaction behavior with views behind a presentation (`SwiftUI.PresentationBackgroundInteraction`).
public struct PresentationBackgroundInteraction: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = PresentationBackgroundInteraction(rawValue: 0)
    public static let disabled = PresentationBackgroundInteraction(rawValue: 1)
    public static let enabled = PresentationBackgroundInteraction(rawValue: 2)
}

/// Interaction behavior of views inside a presentation (`SwiftUI.PresentationContentInteraction`).
public struct PresentationContentInteraction: Sendable, Hashable {
    public let rawValue: Int

    public init(rawValue: Int) {
        self.rawValue = rawValue
    }

    public static let automatic = PresentationContentInteraction(rawValue: 0)
    public static let resizes = PresentationContentInteraction(rawValue: 1)
    public static let scrolls = PresentationContentInteraction(rawValue: 2)
}

// MARK: - PreviewDevice, ProgressiveImmersionAspectRatio, RemoteDeviceIdentifier, and RemoteImmersiveSpace
/// A device configuration for Xcode previews (`SwiftUI.PreviewDevice`).
public struct PreviewDevice: RawRepresentable, ExpressibleByStringLiteral, Sendable, Hashable {
    public var rawValue: String

    public init(rawValue: String) {
        self.rawValue = rawValue
    }

    public init(stringLiteral value: String) {
        self.rawValue = value
    }
}

/// The aspect ratio of a progressive immersion portal (`SwiftUI.ProgressiveImmersionAspectRatio`).
public struct ProgressiveImmersionAspectRatio: Sendable, Hashable {
    public var width: Double
    public var height: Double

    public init(width: Double, height: Double) {
        self.width = width
        self.height = height
    }
}

/// An identifier for a remote device (`SwiftUI.RemoteDeviceIdentifier`).
public struct RemoteDeviceIdentifier: Sendable, Hashable {
    public var id: String

    public init(id: String) {
        self.id = id
    }
}

/// An immersive space hosted on a remote device (`SwiftUI.RemoteImmersiveSpace`).
public struct RemoteImmersiveSpace: Sendable, Hashable {
    public var identifier: String

    public init(identifier: String) {
        self.identifier = identifier
    }
}
