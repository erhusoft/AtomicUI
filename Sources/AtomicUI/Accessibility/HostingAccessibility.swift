#if os(macOS)
import AppKit
@_spi(Host) import AtomicCore

/// Supplies stable AppKit elements for the accessible contents of the current display list.
@MainActor final class HostingAccessibility {
    private enum Key: Hashable { case named(UInt32), press(UInt32), text(UInt32) }

    private struct Record {
        var label: String
        var rect: CGRect
        var role: NSAccessibility.Role
        var action: (() -> Bool)?
    }

    private var elements: [Key: HostingAccessibilityElement] = [:]

    func children(of host: NSView, items: [DisplayListItem], didActivate: @escaping () -> Void) -> [NSAccessibilityElement] {
        let entries = visible(items, in: host.bounds)
        var records: [Key: Record] = [:]
        var order: [Key] = []
        let presses = entries.compactMap { item, frame -> (DisplayListItem, CGRect, HitRegion)? in
            guard case let .hitRegion(region)? = item.content, region.kind == .press || region.kind == .option else {
                return nil
            }
            return (item, frame, region)
        }
        func save(_ key: Key, record: Record) {
            if let prior = records[key] {
                let label = prior.label.isEmpty ? record.label : prior.label
                records[key] = Record(label: label, rect: prior.rect.union(record.rect),
                    role: prior.action == nil ? record.role : prior.role, action: prior.action ?? record.action)
            } else {
                records[key] = record
                order.append(key)
            }
        }
        for (item, frame) in entries {
            switch item.content {
            case let .hitRegion(region)? where region.kind == .press || region.kind == .option:
                let key = item.accessibilityName.map { Key.named($0.identity) } ?? .press(item.identity)
                save(key, record: Record(label: item.accessibilityName?.label ?? "", rect: frame, role: .button,
                                         action: { region._activateFromAccessibility() }))
            case let .text(text, _, _, _, _, _, _, _, _)?:
                let owner = presses.last { press, area, _ in
                    item.accessibilityName == press.accessibilityName && area.contains(CGPoint(x: frame.midX, y: frame.midY))
                }
                let key = item.accessibilityName.map { Key.named($0.identity) }
                    ?? owner.map { Key.press($0.0.identity) } ?? .text(item.identity)
                save(key, record: Record(label: item.accessibilityName?.label ?? text, rect: frame, role: .staticText))
            case .hitRegion?, .lifecycle?, .overlay?:
                break
            default:
                if let name = item.accessibilityName, item.content != nil {
                    save(.named(name.identity), record: Record(label: name.label, rect: frame, role: .image))
                }
            }
        }
        var updated: [Key: HostingAccessibilityElement] = [:]
        let children = order.compactMap { key -> NSAccessibilityElement? in
            guard let record = records[key], !record.label.isEmpty else { return nil }
            let element = elements[key] ?? HostingAccessibilityElement()
            element.setAccessibilityElement(true)
            element.setAccessibilityRole(record.role)
            element.setAccessibilityLabel(record.label)
            element.setAccessibilityParent(host)
            let frame = host.convert(record.rect, to: nil)
            element.setAccessibilityFrame(host.window?.convertToScreen(frame) ?? frame)
            element.setAccessibilityFrameInParentSpace(record.rect)
            element.activate = record.action.map { action in
                { guard action() else { return false }; didActivate(); return true }
            }
            updated[key] = element
            return element
        }
        elements = updated
        return children
    }

    private func visible(_ items: [DisplayListItem], in bounds: CGRect) -> [(DisplayListItem, CGRect)] {
        var clips = [bounds]
        var result: [(DisplayListItem, CGRect)] = []
        for item in items {
            let rect = CGRect(x: item.frame.x, y: item.frame.y, width: item.size.width, height: item.size.height)
            let clip = clips.last ?? bounds
            switch item.content {
            case .beginClip?, .beginMask?:
                clips.append(clip.intersection(rect))
            case .beginOpacity(let alpha)?:
                clips.append(alpha > 0 ? clip : .null)
            case .beginBlend?, .beginShadow?, .beginBlur?, .beginColorMatrix?, .beginAnimation?, .beginTransition?,
                 .beginScale?, .beginTransform?:
                clips.append(clip)
            case .endEffect?:
                if clips.count > 1 { clips.removeLast() }
            default:
                let visible = rect.intersection(clip)
                if !item.isHiddenFromAccessibility && !visible.isNull && !visible.isEmpty {
                    result.append((item, visible))
                }
            }
        }
        return result
    }
}

@MainActor private final class HostingAccessibilityElement: NSAccessibilityElement {
    var activate: (() -> Bool)?

    override func accessibilityPerformPress() -> Bool { activate?() ?? false }
}
#endif
