#if os(macOS)
import AppKit
import Accessibility
@_spi(Host) import AtomicCore

/// Supplies stable AppKit elements for the accessible contents of the current display list.
@MainActor final class HostingAccessibility {
    private enum Key: Hashable { case named(UInt32), press(UInt32), text(UInt32) }

    private struct Record {
        var label: String
        var rect: CGRect
        var role: NSAccessibility.Role
        var action: (() -> Bool)?
        var details: _AccessibilityDetails?
    }

    /// The traits an element has of itself, by what it is.
    private static func ownTraits(_ role: NSAccessibility.Role) -> AccessibilityTraits {
        switch role {
        case .button: .isButton
        case .staticText: .isStaticText
        case .image: .isImage
        default: []
        }
    }

    /// How an element with `traits` and `heading` level is presented.
    private static func role(_ traits: AccessibilityTraits, heading: AccessibilityHeadingLevel?)
        -> (NSAccessibility.Role, NSAccessibility.Subrole?) {
        if traits.contains(.isHeader) || heading != nil { return (NSAccessibility.Role(rawValue: "AXHeading"), nil) }
        if traits.contains(.isSearchField) { return (.textField, .searchField) }
        if traits.contains(.isToggle) { return (.checkBox, nil) }
        if traits.contains(.isLink) { return (.link, nil) }
        if traits.contains(.isButton) { return (.button, nil) }
        if traits.contains(.isImage) { return (.image, nil) }
        if traits.contains(.isStaticText) { return (.staticText, nil) }
        return (.group, nil)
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
                    role: prior.action == nil ? record.role : prior.role, action: prior.action ?? record.action,
                    details: prior.details ?? record.details)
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
                                         action: { region._activateFromAccessibility() },
                                         details: item.accessibilityDetails))
            case let .text(text, _, _, _, _, _, _, _, _)?:
                let owner = presses.last { press, area, _ in
                    item.accessibilityName == press.accessibilityName && area.contains(CGPoint(x: frame.midX, y: frame.midY))
                }
                let key = item.accessibilityName.map { Key.named($0.identity) }
                    ?? owner.map { Key.press($0.0.identity) } ?? .text(item.identity)
                save(key, record: Record(label: item.accessibilityName?.label ?? text, rect: frame, role: .staticText,
                                         details: item.accessibilityDetails))
            case .hitRegion?, .lifecycle?, .overlay?:
                break
            default:
                if let name = item.accessibilityName, item.content != nil {
                    save(.named(name.identity), record: Record(label: name.label, rect: frame, role: .image,
                                                               details: item.accessibilityDetails))
                }
            }
        }
        var updated: [Key: HostingAccessibilityElement] = [:]
        func priority(_ key: Key) -> Double { records[key]?.details?.sortPriority ?? 0 }
        if order.contains(where: { priority($0) != 0 }) {
            order = order.enumerated().sorted { a, b in
                let (first, second) = (priority(a.element), priority(b.element))
                return first != second ? first > second : a.offset < b.offset
            }.map(\.element)
        }
        let children = order.compactMap { key -> NSAccessibilityElement? in
            guard let record = records[key],
                  !record.label.isEmpty || record.details?.value != nil || record.details?.actions.isEmpty == false else { return nil }
            let element = elements[key] ?? HostingAccessibilityElement()
            element.setAccessibilityElement(true)
            let details = record.details ?? _AccessibilityDetails()
            let traits = Self.ownTraits(record.role).union(details.traits).subtracting(details.removedTraits)
            let (role, subrole) = Self.role(traits, heading: details.headingLevel)
            element.setAccessibilityRole(role)
            element.setAccessibilitySubrole(subrole)
            element.setAccessibilityLabel(record.label)
            let level = details.headingLevel.map { NSNumber(value: $0.rawValue) }
            element.setAccessibilityValue(details.value ?? (role.rawValue == "AXHeading" ? level : nil))
            element.setAccessibilityHelp(details.hint)
            element.setAccessibilityIdentifier(details.identifier)
            element.setAccessibilitySelected(traits.contains(.isSelected))
            element.setAccessibilityModal(traits.contains(.isModal))
            element.accessibilityCustomContent = details.customContent.map { content in
                let custom = AXCustomContent(label: content.key.label?.rawString ?? content.key.id, value: content.value)
                custom.importance = content.isHighImportance ? .high : .default
                return custom
            }
            element.setChart(details.chart)
            element.setAccessibilityParent(host)
            // Accessibility measures from the bottom, and the views from the top. In the space of the parent, the
            // frame stays right when the window moves.
            var frame = record.rect
            if host.isFlipped { frame.origin.y = host.bounds.height - frame.maxY }
            element.setAccessibilityFrameInParentSpace(frame)
            let press = details.actions.last { $0.name.isEmpty }?.handler
            element.activate = (press.map { action in { action(); return true } } ?? record.action).map { action in
                { guard action() else { return false }; didActivate(); return true }
            }
            element.adjust = details.adjust.map { adjust in { adjust($0); didActivate() } }
            let named = details.actions.filter { !$0.name.isEmpty }
            element.setAccessibilityCustomActions(named.isEmpty ? nil : named.map { action in
                NSAccessibilityCustomAction(name: action.name) { action.handler(); didActivate(); return true }
            })
            element.setAccessibilityUserInputLabels(details.inputLabels.isEmpty ? nil : details.inputLabels)
            if let point = details.activationPoint, let window = host.window {
                let local = switch point {
                case .unit(let unit): CGPoint(x: record.rect.minX + record.rect.width * unit.x,
                                              y: record.rect.minY + record.rect.height * unit.y)
                case .absolute(let x, let y): CGPoint(x: x, y: y)
                }
                element.setAccessibilityActivationPoint(window.convertPoint(toScreen: host.convert(local, to: nil)))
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

@MainActor private final class HostingAccessibilityElement: NSAccessibilityElement, @preconcurrency AXCustomContentProvider, @preconcurrency AXChart {
    var activate: (() -> Bool)?
    var adjust: ((_ isIncrement: Bool) -> Void)?
    var accessibilityCustomContent: [AXCustomContent]! = []
    /// The chart whose description the element keeps: the first one, brought up to date by the next.
    private var chart: _AccessibilityChart?

    var accessibilityChartDescriptor: AXChartDescriptor? {
        get { chart?.makeDescriptor() }
        set {}
    }

    func setChart(_ latest: _AccessibilityChart?) {
        guard let latest else {
            chart = nil
            return
        }
        if let chart, chart.hasDescriptor {
            _ = chart.makeDescriptor(updatingFrom: latest)
        } else {
            chart = latest
        }
    }

    override func accessibilityPerformIncrement() -> Bool { step(true) }
    override func accessibilityPerformDecrement() -> Bool { step(false) }

    private nonisolated func step(_ isIncrement: Bool) -> Bool {
        nonisolated(unsafe) let element = self
        return MainActor.assumeIsolated {
            guard let adjust = element.adjust else { return false }
            adjust(isIncrement)
            return true
        }
    }

    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        nonisolated(unsafe) let element = self
        if selector == #selector(accessibilityPerformIncrement) || selector == #selector(accessibilityPerformDecrement) {
            return MainActor.assumeIsolated { element.adjust != nil }
        }
        return super.isAccessibilitySelectorAllowed(selector)
    }

    override func accessibilityPerformPress() -> Bool {
        nonisolated(unsafe) let element = self
        return MainActor.assumeIsolated { element.activate?() ?? false }
    }
}
#endif
