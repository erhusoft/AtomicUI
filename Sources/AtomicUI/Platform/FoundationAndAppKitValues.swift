@_spi(Host) import AtomicCore
#if os(macOS)
import AppKit
import CoreText
import Foundation
#endif

extension CGPoint {
    /// Where a projection takes the point (`CGPoint.applying(_:)` of SwiftUI).
    public func applying(_ m: ProjectionTransform) -> CGPoint {
        let w = m.m13 * x + m.m23 * y + m.m33
        // What is level with the eye is infinitely far, as in SwiftUI.
        guard w != 0 else { return CGPoint(x: CGFloat.infinity, y: .infinity) }
        return CGPoint(x: (m.m11 * x + m.m21 * y + m.m31) / w, y: (m.m12 * x + m.m22 * y + m.m32) / w)
    }
}

#if os(macOS)

extension NSColor {
    /// The color of AppKit that looks as `color` in the light and in the dark (`NSColor.init(_:)` of SwiftUI).
    public convenience init(_ color: Color) {
        func resolved(isDark: Bool) -> Color.Resolved {
            var environment = EnvironmentValues()
            environment.colorScheme = isDark ? .dark : .light
            return color.resolve(in: environment)
        }
        func components(_ color: Color.Resolved) -> [CGFloat] {
            [color.red, color.green, color.blue, color.opacity].map { CGFloat($0) }
        }
        let light = components(resolved(isDark: false)), dark = components(resolved(isDark: true))
        if light == dark {
            self.init(colorSpace: .extendedSRGB, components: light, count: 4)
        } else {
            self.init(name: nil) { appearance in
                let isDark = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua
                return NSColor(colorSpace: .extendedSRGB, components: isDark ? dark : light, count: 4)
            }
        }
    }
}

extension NSUserActivity {
    /// What can go wrong with a typed payload (`NSUserActivity.TypedPayloadError` of SwiftUI).
    public enum TypedPayloadError: Error {
        case invalidContent
        case encodingError
    }

    /// Reads what `setTypedPayload(_:)` wrote (`NSUserActivity.typedPayload(_:)` of SwiftUI).
    public func typedPayload<T: Codable>(_ type: T.Type) throws -> T {
        let values = Dictionary(uniqueKeysWithValues: (userInfo ?? [:]).compactMap { key, value in
            (key as? String).map { ($0, value) }
        })
        guard PropertyListSerialization.propertyList(values, isValidFor: .binary) else { throw TypedPayloadError.invalidContent }
        let data = try PropertyListSerialization.data(fromPropertyList: values, format: .binary, options: 0)
        return try PropertyListDecoder().decode(type, from: data)
    }

    /// Makes the values of `payload` the information of the activity (`NSUserActivity.setTypedPayload(_:)` of SwiftUI).
    public func setTypedPayload<T: Codable>(_ payload: T) throws {
        let data = try PropertyListEncoder().encode(payload)
        guard let values = try PropertyListSerialization.propertyList(from: data, format: nil) as? [String: Any] else {
            throw TypedPayloadError.encodingError
        }
        userInfo = values
    }
}
#endif
