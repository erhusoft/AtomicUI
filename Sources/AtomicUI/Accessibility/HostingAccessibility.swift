#if os(macOS)
import AppKit
import Accessibility
@_spi(Host) import AtomicCore

/// Gives assistive technologies the elements of what a view draws, which stay the same while the views they are for do.
@MainActor final class HostingAccessibility {
    private struct Key: Hashable {
        let identity: UInt32
        /// Tells apart the elements that one view gives.
        let occurrence: Int
    }

    private var elements: [Key: HostingAccessibilityElement] = [:]
    /// What the views of the platform were told of themselves.
    private var told: [ObjectIdentifier: PlatformViewDescription] = [:]
    /// The elements at the top, once something has asked for them.
    private(set) var children: [Any]?
    private var tree = _AccessibilityTree([])
    private var isStale = true
    private var isWaiting = false
    fileprivate weak var host: NSView?
    /// Runs after something was done, to show what came of it.
    fileprivate var didAct: () -> Void = {}
    fileprivate var keyboard: _AccessibilityKeyboard?

    /// What is drawn has changed. Whoever has asked for the elements hears of it a little later, not on every frame.
    func itemsChanged(_ update: @escaping () -> Void) {
        isStale = true
        guard children != nil, !isWaiting else { return }
        isWaiting = true
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1) { [weak self] in
            guard let self else { return }
            isWaiting = false
            if isStale { update() }
        }
    }

    /// The elements of `items`, which `host` draws.
    func update(_ items: [DisplayListItem], in host: NSView, keyboard: _AccessibilityKeyboard?,
                platformChildren: (PlatformViewHandle) -> [Any], didAct: @escaping () -> Void) -> [Any] {
        self.host = host
        self.didAct = didAct
        self.keyboard = keyboard
        guard isStale || children == nil else { return children ?? [] }
        isStale = false
        tree = _AccessibilityTree(items, symbolLabel: _symbolDescription)

        var updated: [Key: HostingAccessibilityElement] = [:], count: [UInt32: Int] = [:]
        var linked: [_AccessibilityLink: [Any]] = [:]
        var isNew = false
        var platformNodes: [(view: NSAccessibilityProtocol, details: _AccessibilityDetails, label: String)] = []
        func make(_ nodes: [_AccessibilityNode], in parent: Any) -> [Any] {
            nodes.flatMap { node -> [Any] in
                if let handle = node.platformView {
                    let views = platformChildren(handle)
                    for link in node.details.links { linked[link, default: []] += views }
                    // A control answers through its cell.
                    if views.count == 1, let view = views[0] as? NSAccessibilityProtocol { platformNodes.append((view, node.details, node.label)) }
                    return views
                }
                let key = Key(identity: node.identity, occurrence: count[node.identity, default: 0])
                count[node.identity] = key.occurrence + 1
                let element = elements[key] ?? HostingAccessibilityElement(owner: self)
                if elements[key] == nil { isNew = true }
                updated[key] = element
                element.show(node, in: host, parent: parent)
                element.setAccessibilityChildren(node.children.isEmpty ? [] : make(node.children, in: element))
                for link in node.details.links { linked[link, default: []].append(element) }
                return [element]
            }
        }
        let made = make(tree.nodes, in: host)
        for element in updated.values { element.tie(to: linked) }
        let known = told
        told = [:]
        for (view, details, label) in platformNodes {
            var description = known[ObjectIdentifier(view)] ?? PlatformViewDescription()
            description.tell(view, label: label, details: details, title: details.links.lazy.compactMap { link -> Any? in
                if case .content(let id) = link { linked[.label(id)]?.first } else { nil }
            }.first)
            told[ObjectIdentifier(view)] = description
        }
        let hadChildren = children != nil
        let isGone = elements.keys.contains { updated[$0] == nil }
        elements = updated
        children = made
        if hadChildren {
            if isNew || isGone { NSAccessibility.post(element: host, notification: .layoutChanged) }
            for element in updated.values { element.announceChanges() }
        }
        return made
    }

    /// The innermost element that has the focus.
    var focusedElement: Any? {
        func find(in elements: [Any]) -> HostingAccessibilityElement? {
            for case let element as HostingAccessibilityElement in elements {
                if let inner = find(in: element.accessibilityChildren() ?? []) { return inner }
                if element.isAccessibilityFocused() { return element }
            }
            return nil
        }
        return find(in: children ?? [])
    }

    /// The element that `target` of a rotor stands for.
    fileprivate func element(for target: _AccessibilityRotor.Entry.Target, of owner: HostingAccessibilityElement) -> HostingAccessibilityElement? {
        switch target {
        case .own: return owner
        case .named(let id): return elements.values.first { $0.details.links.contains(.rotorEntry(id)) }
        case .id(let id):
            guard let node = tree.node(withID: id) else { return nil }
            return elements[Key(identity: node.identity, occurrence: 0)]
        }
    }
}

/// What SwiftUI's modifiers say of a view of the platform. The view says the rest of itself.
@MainActor private struct PlatformViewDescription {
    private var label: String?, help: String?, identifier: String?
    private var hasTitle = false

    mutating func tell(_ view: NSAccessibilityProtocol, label: String, details: _AccessibilityDetails, title: Any?) {
        /// Changes what the view was told here, and leaves alone what it knew.
        func update(_ told: inout String?, to new: String?, _ set: (String?) -> Void) {
            guard told != new else { return }
            told = new
            set(new)
        }
        update(&self.label, to: label.isEmpty ? nil : label) { view.setAccessibilityLabel($0) }
        update(&help, to: details.hint) { view.setAccessibilityHelp($0) }
        update(&identifier, to: details.identifier) { view.setAccessibilityIdentifier($0) }
        if title != nil || hasTitle { view.setAccessibilityTitleUIElement(title) }
        hasTitle = title != nil
    }
}

/// Reads and moves the keyboard for assistive technologies.
struct _AccessibilityKeyboard {
    let current: () -> UInt64?
    let give: (Bool, UInt64) -> Void
    /// Presses Return in what has the keyboard.
    let submit: () -> Void
}

/// What the system calls a symbol, in the language of the person.
func _symbolDescription(_ name: String) -> String? {
    AppKit.NSImage(systemSymbolName: name, accessibilityDescription: nil)?.accessibilityDescription
}

private extension _AccessibilityRole {
    /// How the platform calls it.
    var platform: (NSAccessibility.Role, NSAccessibility.Subrole?) {
        switch self {
        case .staticText: (.staticText, nil)
        case .image: (.image, nil)
        case .heading: (NSAccessibility.Role(rawValue: "AXHeading"), nil)
        case .group: (.group, nil)
        case .unknown: (.unknown, nil)
        case .button: (.button, nil)
        case .link: (.link, nil)
        case .popUpButton: (.popUpButton, nil)
        case .menuButton: (.menuButton, nil)
        case .disclosure: (.disclosureTriangle, nil)
        case .checkBox: (.checkBox, nil)
        case .switch: (.checkBox, .switch)
        case .toggle: (.checkBox, .toggle)
        case .radioButton: (.radioButton, nil)
        case .slider: (.slider, nil)
        case .stepper: (.incrementor, nil)
        case .textField: (.textField, nil)
        case .secureField: (.textField, .secureTextField)
        case .textArea: (.textArea, nil)
        case .colorWell: (.colorWell, nil)
        case .date: (NSAccessibility.Role(rawValue: "AXDateTimeArea"), nil)
        case .radioGroup: (.radioGroup, nil)
        case .progress: (.progressIndicator, nil)
        case .busy: (.busyIndicator, nil)
        case .scrollArea: (.scrollArea, nil)
        case .list: (.outline, nil)
        case .table: (.table, nil)
        case .row: (.row, .outlineRow)
        case .cell: (.cell, nil)
        case .columnHeader: (.button, .sortButton)
        case .tab: (.radioButton, .tabButtonSubrole)
        case .tabGroup: (.tabGroup, nil)
        case .split: (.splitGroup, nil)
        case .splitter: (.splitter, nil)
        }
    }

    /// The role after the traits a view was given, or that were taken from it.
    func changed(by details: _AccessibilityDetails) -> (NSAccessibility.Role, NSAccessibility.Subrole?) {
        let own: AccessibilityTraits = switch self {
        case .button: .isButton
        case .link: .isLink
        case .staticText: .isStaticText
        case .image: .isImage
        case .heading: .isHeader
        case .toggle, .checkBox, .switch: .isToggle
        default: []
        }
        let added = details.traits.subtracting(details.removedTraits).subtracting(own)
        // What has its own elements stays what it is.
        if self == .group || self == .list || self == .row || self == .scrollArea { return platform }
        if added.contains(.isHeader) { return _AccessibilityRole.heading.platform }
        if added.contains(.isSearchField) { return (.textField, .searchField) }
        if added.contains(.isToggle) { return _AccessibilityRole.toggle.platform }
        if added.contains(.isLink) { return _AccessibilityRole.link.platform }
        if added.contains(.isButton), !isPressed { return _AccessibilityRole.button.platform }
        if added.contains(.isImage) { return _AccessibilityRole.image.platform }
        if added.contains(.isStaticText) { return _AccessibilityRole.staticText.platform }
        if !own.isEmpty, details.removedTraits.isSuperset(of: own) { return _AccessibilityRole.unknown.platform }
        // Something to press is a button, whatever draws it.
        if details.actions.contains(where: { $0.kind == .press }) {
            switch self {
            case .staticText, .image, .unknown: return _AccessibilityRole.button.platform
            default: break
            }
        }
        return platform
    }

    private var isPressed: Bool {
        switch self {
        case .button, .link, .popUpButton, .menuButton, .disclosure, .checkBox, .switch, .toggle, .radioButton, .tab: true
        default: false
        }
    }
}

private extension _AccessibilityText {
    /// The line with a character.
    func line(of character: Int) -> Int { max(0, (lineStarts().lastIndex { $0 <= character }) ?? 0) }
}

private extension String {
    /// Where some characters are, as far as there are.
    func indices(ofCharacters range: Range<Int>) -> Range<String.Index> {
        let start = index(startIndex, offsetBy: range.lowerBound, limitedBy: endIndex) ?? endIndex
        return start..<(index(start, offsetBy: range.count, limitedBy: endIndex) ?? endIndex)
    }

    /// The characters at a place given in UTF-16 units.
    func characters(at range: NSRange) -> Range<Int>? {
        guard let range = Range(range, in: self) else { return nil }
        let start = distance(from: startIndex, to: range.lowerBound)
        return start..<(start + distance(from: range.lowerBound, to: range.upperBound))
    }
}

private extension NSAccessibility.Subrole {
    static let tabButtonSubrole = NSAccessibility.Subrole(rawValue: "AXTabButton")
}

@MainActor private final class HostingAccessibilityElement: NSAccessibilityElement, @preconcurrency AXCustomContentProvider, @preconcurrency AXChart {
    private weak var owner: HostingAccessibility?
    private(set) var details = _AccessibilityDetails()
    private var node: _AccessibilityNode?
    /// What was last said of it, to tell when it changes.
    private var announced: (value: String, isFocused: Bool, selection: Range<Int>?)?
    private var rotorSearches: [RotorSearch] = []
    var accessibilityCustomContent: [AXCustomContent]! = []
    /// The chart whose description the element keeps: the first one, brought up to date by the next.
    private var chart: _AccessibilityChart?

    init(owner: HostingAccessibility) {
        self.owner = owner
        super.init()
        setAccessibilityElement(true)
    }

    /// Takes what `node` says.
    func show(_ node: _AccessibilityNode, in host: NSView, parent: Any) {
        self.node = node
        details = node.details
        let traits = details.traits.subtracting(details.removedTraits)
        let (role, subrole) = node.role.changed(by: details)
        setAccessibilityRole(role)
        setAccessibilitySubrole(subrole)
        // A text is the value of its element, which has a label of its own only when it was given another value.
        let isText = role == .staticText && details.value == nil && details.number == nil
        setAccessibilityLabel(isText || node.label.isEmpty ? nil : node.label)
        super.setAccessibilityValue(value(isText: isText, role: role))
        setAccessibilityMinValue(details.range.map { NSNumber(value: $0.lowerBound) })
        setAccessibilityMaxValue(details.range.map { NSNumber(value: $0.upperBound) })
        setAccessibilityPlaceholderValue(details.placeholder)
        setAccessibilityHelp(details.hint)
        setAccessibilityIdentifier(details.identifier)
        setAccessibilityEnabled(details.isDisabled != true)
        setAccessibilitySelected(traits.contains(.isSelected))
        setAccessibilityModal(traits.contains(.isModal))
        accessibilityCustomContent = details.customContent.map { content in
            let custom = AXCustomContent(label: content.key.label?.rawString ?? content.key.id, value: content.value)
            custom.importance = content.isHighImportance ? .high : .default
            return custom
        }
        setChart(details.chart)
        setAccessibilityParent(parent)
        setAccessibilityFrame(screenFrame(of: node.frame, in: host))
        // The last one given is the first one offered.
        let named = details.actions.filter { !$0.name.isEmpty }.reversed()
        setAccessibilityCustomActions(named.isEmpty ? nil : named.map { action in
            NSAccessibilityCustomAction(name: action.name) { [weak self] in self?.run(action.handler) ?? false }
        })
        setAccessibilityUserInputLabels(details.inputLabels.isEmpty ? nil : details.inputLabels)
        setRotors(details.rotors)
    }

    private func value(isText: Bool, role: NSAccessibility.Role) -> Any? {
        if isText { return node?.label }
        if let value = details.value { return value }
        if let date = details.date { return date }
        if let number = details.number { return NSNumber(value: number) }
        // Something given the trait of a toggle is off until it says otherwise.
        if role == .checkBox { return NSNumber(value: 0) }
        return role.rawValue == "AXHeading" ? details.headingLevel.map { NSNumber(value: $0.rawValue) } : nil
    }

    // MARK: Where it is

    /// Accessibility measures from the bottom of the screen, and the views from their top.
    private func screenFrame(of rect: LayoutRect, in host: NSView) -> NSRect {
        let local = NSRect(x: rect.minX, y: host.isFlipped ? rect.minY : host.bounds.height - rect.maxY,
                           width: rect.width, height: rect.height)
        guard let window = host.window else { return local }
        return window.convertToScreen(host.convert(local, to: nil))
    }

    // The window may have moved since the element was made.
    override func accessibilityFrame() -> NSRect {
        onMain { element in
            guard let node = element.node, let host = element.owner?.host else { return .zero }
            return element.screenFrame(of: node.frame, in: host)
        }
    }

    override func accessibilityActivationPoint() -> NSPoint {
        onMain { element in
            let frame = element.accessibilityFrame()
            switch element.details.activationPoint {
            case .unit(let unit)?:
                return NSPoint(x: frame.minX + frame.width * unit.x, y: frame.maxY - frame.height * unit.y)
            case .absolute(let x, let y)?:
                guard let host = element.owner?.host else { return .zero }
                return element.screenFrame(of: LayoutRect(x: x, y: y, width: 0, height: 0), in: host).origin
            case nil:
                return NSPoint(x: frame.midX, y: frame.midY)
            }
        }
    }

    // MARK: What it is tied to

    func tie(to linked: [_AccessibilityLink: [Any]]) {
        var titles: [Any] = [], titled: [Any] = [], group: [Any] = []
        for link in details.links {
            switch link {
            case .label(let id): titled += linked[.content(id)] ?? []
            case .content(let id): titles += linked[.label(id)] ?? []
            case .group: group += (linked[link] ?? []).filter { ($0 as AnyObject) !== self }
            case .rotorEntry: break
            }
        }
        setAccessibilityTitleUIElement(titles.first)
        setAccessibilityServesAsTitleForUIElements(titled.isEmpty ? nil : titled)
        setAccessibilityLinkedUIElements(group.isEmpty ? nil : group)
    }

    private func setRotors(_ rotors: [_AccessibilityRotor]) {
        // A rotor under way keeps its place while the element is brought up to date.
        if rotors.count != rotorSearches.count || zip(rotors, rotorSearches).contains(where: { $0.label != $1.rotor.label || $0.system != $1.rotor.system }) {
            rotorSearches = rotors.map { RotorSearch($0, of: self) }
            // The last one given is the first one offered.
            setAccessibilityCustomRotors(rotorSearches.reversed().map(\.custom))
        } else {
            for (search, rotor) in zip(rotorSearches, rotors) { search.rotor = rotor }
        }
    }

    fileprivate func element(for target: _AccessibilityRotor.Entry.Target) -> HostingAccessibilityElement? {
        owner?.element(for: target, of: self)
    }

    fileprivate var text: String { node?.label ?? "" }

    var accessibilityChartDescriptor: AXChartDescriptor? {
        get { chart?.makeDescriptor() }
        set {}
    }

    private func setChart(_ latest: _AccessibilityChart?) {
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

    // MARK: What can be done with it

    /// Runs `body` where AppKit always asks.
    private nonisolated func onMain<T: Sendable>(_ body: @MainActor (HostingAccessibilityElement) -> T) -> T {
        nonisolated(unsafe) let element = self
        return MainActor.assumeIsolated { body(element) }
    }

    private func run(_ action: () -> Void) -> Bool {
        guard details.isDisabled != true else { return false }
        action()
        owner?.didAct()
        return true
    }

    private func action(_ kind: _AccessibilityAction.Kind) -> (() -> Void)? {
        details.actions.last { $0.kind == kind }?.handler
    }

    private nonisolated func perform(_ kind: _AccessibilityAction.Kind) -> Bool {
        onMain { element in element.action(kind).map(element.run) ?? false }
    }

    private nonisolated func step(_ isIncrement: Bool) -> Bool {
        onMain { element in element.details.adjust.map { adjust in element.run { adjust(isIncrement) } } ?? false }
    }

    override func accessibilityPerformPress() -> Bool { perform(.press) }
    override func accessibilityPerformCancel() -> Bool { perform(.cancel) }
    override func accessibilityPerformDelete() -> Bool { perform(.delete) }
    override func accessibilityPerformShowMenu() -> Bool { perform(.showMenu) }
    override func accessibilityPerformIncrement() -> Bool { step(true) }
    override func accessibilityPerformDecrement() -> Bool { step(false) }

    override func setAccessibilityValue(_ value: Any?) {
        guard let text = value as? String ?? (value as? NSAttributedString)?.string else { return }
        onMain { element in
            if let set = element.details.setValue { _ = element.run { set(text) } }
        }
    }

    /// Return, in a field.
    override func accessibilityPerformConfirm() -> Bool {
        onMain { element in
            guard element.canConfirm, let region = element.details.keyboardRegion, let keyboard = element.owner?.keyboard else { return false }
            return element.run {
                if keyboard.current() != region { keyboard.give(true, region) }
                keyboard.submit()
            }
        }
    }

    private var canConfirm: Bool { details.text != nil && node?.role != .textArea && details.keyboardRegion != nil }

    // MARK: Its text, whose places are given in UTF-16 units

    private nonisolated func inText<T: Sendable>(_ otherwise: T, _ body: @MainActor (_AccessibilityText, String) -> T) -> T {
        onMain { element in element.details.text.map { body($0, $0.text()) } ?? otherwise }
    }

    override func accessibilityNumberOfCharacters() -> Int { inText(0) { $1.utf16.count } }
    override func accessibilityVisibleCharacterRange() -> NSRange { NSRange(location: 0, length: accessibilityNumberOfCharacters()) }

    override func accessibilitySelectedText() -> String? {
        inText(nil) { field, text in String(text[text.indices(ofCharacters: field.selection())]) }
    }

    override func accessibilitySelectedTextRange() -> NSRange {
        inText(NSRange(location: 0, length: 0)) { field, text in NSRange(text.indices(ofCharacters: field.selection()), in: text) }
    }

    override func setAccessibilitySelectedTextRange(_ range: NSRange) {
        onMain { element in
            guard let field = element.details.text, let chosen = field.text().characters(at: range) else { return }
            _ = element.run { field.select(chosen) }
        }
    }

    override func setAccessibilitySelectedText(_ new: String?) {
        onMain { element in
            if let field = element.details.text { _ = element.run { field.replaceSelection(new ?? "") } }
        }
    }

    override func accessibilityString(for range: NSRange) -> String? {
        inText(nil) { _, text in Range(range, in: text).map { String(text[$0]) } }
    }

    override func accessibilityAttributedString(for range: NSRange) -> NSAttributedString? {
        accessibilityString(for: range).map { NSAttributedString(string: $0) }
    }

    /// The whole field: where each character is drawn is not told.
    override func accessibilityFrame(for range: NSRange) -> NSRect { accessibilityFrame() }

    override func accessibilityInsertionPointLineNumber() -> Int {
        inText(0) { field, _ in field.line(of: field.selection().upperBound) }
    }

    override func accessibilityLine(for index: Int) -> Int {
        inText(0) { field, text in field.line(of: text.characters(at: NSRange(location: index, length: 0))?.lowerBound ?? text.count) }
    }

    override func accessibilityRange(forLine line: Int) -> NSRange {
        inText(NSRange(location: NSNotFound, length: 0)) { field, text in
            let starts = field.lineStarts()
            guard starts.indices.contains(line) else { return NSRange(location: NSNotFound, length: 0) }
            let end = line + 1 < starts.count ? starts[line + 1] : text.count
            return NSRange(text.indices(ofCharacters: starts[line]..<max(starts[line], end)), in: text)
        }
    }

    override func isAccessibilityFocused() -> Bool {
        onMain { element in
            if element.details.focus.contains(where: { $0.get() }) { return true }
            return element.details.keyboardRegion.map { $0 == element.owner?.keyboard?.current() } ?? false
        }
    }

    override func setAccessibilityFocused(_ isFocused: Bool) {
        onMain { element in
            _ = element.run {
                for focus in element.details.focus where focus.get() != isFocused { focus.set(isFocused) }
                if let region = element.details.keyboardRegion { element.owner?.keyboard?.give(isFocused, region) }
            }
        }
    }

    /// Says what has changed since the last time.
    func announceChanges() {
        let value = accessibilityValue().map { "\($0)" } ?? "", isFocused = isAccessibilityFocused()
        let selection = details.text?.selection()
        defer { announced = (value, isFocused, selection) }
        guard let announced else { return }
        if announced.value != value { NSAccessibility.post(element: self, notification: .valueChanged) }
        if announced.selection != selection { NSAccessibility.post(element: self, notification: .selectedTextChanged) }
        if isFocused, !announced.isFocused { NSAccessibility.post(element: self, notification: .focusedUIElementChanged) }
    }

    override func isAccessibilitySelectorAllowed(_ selector: Selector) -> Bool {
        let isAllowed: Bool? = onMain { element in
            switch selector {
            case #selector(accessibilityPerformPress): element.action(.press) != nil
            case #selector(accessibilityPerformCancel): element.action(.cancel) != nil
            case #selector(accessibilityPerformDelete): element.action(.delete) != nil
            case #selector(accessibilityPerformShowMenu): element.action(.showMenu) != nil
            case #selector(accessibilityPerformIncrement), #selector(accessibilityPerformDecrement): element.details.adjust != nil
            case #selector(accessibilityPerformConfirm): element.canConfirm
            case #selector(setAccessibilitySelectedText(_:)), #selector(setAccessibilitySelectedTextRange(_:)):
                element.details.text != nil && element.details.isDisabled != true
            case #selector(accessibilitySelectedText), #selector(accessibilitySelectedTextRange),
                 #selector(accessibilityNumberOfCharacters), #selector(accessibilityVisibleCharacterRange),
                 #selector(accessibilityInsertionPointLineNumber), #selector(accessibilityLine(for:)),
                 #selector(accessibilityRange(forLine:)), #selector(accessibilityString(for:)),
                 #selector(accessibilityAttributedString(for:)): element.details.text != nil
            case #selector(accessibilityPerformPick), #selector(accessibilityPerformRaise),
                 #selector(accessibilityPerformShowAlternateUI), #selector(accessibilityPerformShowDefaultUI): false
            case #selector(setAccessibilityValue(_:)): element.details.setValue != nil
            case #selector(setAccessibilityFocused(_:)): !element.details.focus.isEmpty || element.details.keyboardRegion != nil
            default: nil
            }
        }
        return isAllowed ?? super.isAccessibilitySelectorAllowed(selector)
    }

    // MARK: Scrolling, which has no methods of its own

    private static let scrolls: [(name: String, edge: Edge)] = [
        ("AXScrollUpByPage", .top), ("AXScrollDownByPage", .bottom), ("AXScrollLeftByPage", .leading), ("AXScrollRightByPage", .trailing),
    ]

    @available(macOS, deprecated: 10.10)
    override func accessibilityActionNames() -> [NSAccessibility.Action] {
        let names = super.accessibilityActionNames()
        return onMain { element in
            element.details.scroll == nil ? names : names + Self.scrolls.map { NSAccessibility.Action(rawValue: $0.name) }
        }
    }

    @available(macOS, deprecated: 10.10)
    override func accessibilityPerformAction(_ action: NSAccessibility.Action) {
        guard let edge = Self.scrolls.first(where: { $0.name == action.rawValue })?.edge else {
            super.accessibilityPerformAction(action)
            return
        }
        onMain { element in
            if let scroll = element.details.scroll { _ = element.run { scroll(edge) } }
        }
    }
}

/// Goes through the entries of a rotor.
@MainActor private final class RotorSearch: NSObject, @preconcurrency NSAccessibilityCustomRotorItemSearchDelegate,
    @preconcurrency NSAccessibilityElementLoading {
    var rotor: _AccessibilityRotor
    private weak var element: HostingAccessibilityElement?
    private(set) lazy var custom: NSAccessibilityCustomRotor = {
        if let system = rotor.system, let type = NSAccessibilityCustomRotor.RotorType(name: system) {
            return NSAccessibilityCustomRotor(rotorType: type, itemSearchDelegate: self)
        }
        return NSAccessibilityCustomRotor(label: rotor.label, itemSearchDelegate: self)
    }()

    init(_ rotor: _AccessibilityRotor, of element: HostingAccessibilityElement) {
        self.rotor = rotor
        self.element = element
    }

    /// Remembers which entry a result was for.
    private final class Result: NSAccessibilityCustomRotor.ItemResult {
        var index = 0
    }

    func rotor(_ custom: NSAccessibilityCustomRotor, resultFor parameters: NSAccessibilityCustomRotor.SearchParameters)
        -> NSAccessibilityCustomRotor.ItemResult? {
        guard let element else { return nil }
        let entries = rotor.entries(), isNext = parameters.searchDirection == .next
        let candidates = entries.indices.filter { index in
            parameters.filterString.isEmpty || entries[index].label?.localizedCaseInsensitiveContains(parameters.filterString) == true
        }
        let current = (parameters.currentItem as? Result)?.index
        let found = isNext ? candidates.first { $0 > current ?? -1 } : candidates.last { $0 < current ?? entries.count }
        guard let found else { return nil }
        let entry = entries[found]
        entry.prepare()
        let result: Result
        if let target = element.element(for: entry.target) {
            // The class has the methods of the protocol, though it does not say so.
            result = Result(targetElement: unsafeBitCast(target, to: (any NSAccessibilityElementProtocol).self))
        } else {
            // One that is not made yet is found when a person goes to it.
            result = Result(itemLoadingToken: found as NSNumber, customLabel: entry.label ?? "")
            custom.itemLoadingDelegate = self
        }
        result.index = found
        if let range = entry.textRange {
            result.targetRange = NSRange(range, in: element.text)
            result.customLabel = entry.label ?? String(element.text[range])
        } else {
            result.customLabel = entry.label
        }
        return result
    }

    func accessibilityElement(withToken token: any NSAccessibilityLoadingToken) -> (any NSAccessibilityElementProtocol)? {
        guard let element, let index = token as? Int, let entry = rotor.entries().dropFirst(index).first else { return nil }
        entry.prepare()
        return element.element(for: entry.target).map { unsafeBitCast($0, to: (any NSAccessibilityElementProtocol).self) }
    }
}

private extension NSAccessibilityCustomRotor.RotorType {
    init?(name: String) {
        switch name {
        case "headings": self = .heading
        case "h1": self = .headingLevel1
        case "h2": self = .headingLevel2
        case "h3": self = .headingLevel3
        case "h4": self = .headingLevel4
        case "h5": self = .headingLevel5
        case "h6": self = .headingLevel6
        case "links": self = .link
        case "links.visited": self = .visitedLink
        case "landmarks": self = .landmark
        case "boldText": self = .boldText
        case "italicText": self = .italicText
        case "underlineText": self = .underlinedText
        case "misspelledWords": self = .misspelledWord
        case "images": self = .image
        case "tables": self = .table
        case "lists": self = .list
        case "textFields": self = .textField
        default: return nil
        }
    }
}
#endif

#if os(Windows)
import Foundation
import CAtomicKitWin
import AtomicKit
@_spi(Host) import AtomicCore

// ── El árbol de accesibilidad de un hosting view, servido a UI Automation ───
extension NSHostingView {
    /// Schedules an update of the UI Automation tree when `presentedItems` actually changed.
    /// The first push runs immediately so UIA clients see the tree right away; subsequent rapid updates
    /// (e.g. 60 Hz animations or scrolling) are debounced to 100 ms, matching macOS `HostingAccessibility`.
    func pushWindowsAccessibilityTree() {
        guard let window, window.contentView === self, window.hwnd != nil else { return }
        if let last = windowsLastUiaItems, Self.sameBuffer(last, presentedItems) { return }
        if windowsLastUiaItems == nil {
            windowsLastUiaItems = presentedItems
            commitWindowsAccessibilityTree()
            return
        }
        windowsLastUiaItems = presentedItems
        guard windowsUiaPending == nil else { return }
        let work = DispatchWorkItem { [weak self] in
            MainActor.assumeIsolated {
                guard let self else { return }
                self.windowsUiaPending = nil
                self.commitWindowsAccessibilityTree()
            }
        }
        windowsUiaPending = work
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.1, execute: work)
    }

    /// Puts the tree of UI Automation up to date: the nodes of the display list, flattened with the ids their place
    /// gives them, and the rects in the coordinates of the client of the window.
    private func commitWindowsAccessibilityTree() {
        guard let window, window.contentView === self, let hwnd = window.hwnd else { return }
        let tree = _AccessibilityTree(presentedItems)
        guard !tree.nodes.isEmpty else { return }
        var flat: [FlatAccessibilityNode] = []
        func add(_ node: _AccessibilityNode, parent: Int32) -> Int32 {
            let id = Int32(flat.count + 1)
            flat.append(FlatAccessibilityNode(node: node, parent: parent))
            for child in node.children { _ = add(child, parent: id) }
            return id
        }
        for node in tree.nodes { _ = add(node, parent: 0) }

        // El nodo 0 es la ventana; los elementos de las vistas cuelgan de él.
        // Mantener los buffers UTF-8 vivos durante toda la llamada a setTree.
        let offsetX = frame.origin.x, offsetY = frame.origin.y
        var cStrings: [UnsafeMutablePointer<CChar>] = []
        func strdupCopy(_ s: String) -> UnsafePointer<CChar> {
            let bytes = Array(s.utf8) + [0]
            let ptr = UnsafeMutablePointer<CChar>.allocate(capacity: bytes.count)
            for (i, b) in bytes.enumerated() { ptr[i] = CChar(bitPattern: b) }
            cStrings.append(ptr)
            return UnsafePointer(ptr)
        }
        defer { for ptr in cStrings { ptr.deallocate() } }

        var nodes: [AtkUiaNode] = [
            AtkUiaNode(id: 0, parent: -1, name: strdupCopy(window.title),
                       controlType: 50033 /* Pane */,
                       x: Int32(frame.origin.x), y: Int32(frame.origin.y),
                       w: Int32(frame.size.width), h: Int32(frame.size.height), isButton: 0),
        ]
        for entry in flat {
            nodes.append(AtkUiaNode(
                id: Int32(nodes.count),
                parent: entry.parent,
                name: strdupCopy(entry.node.spoken),
                controlType: windowsControlType(of: entry.node.role),
                x: Int32(entry.node.frame.origin.x + offsetX),
                y: Int32(entry.node.frame.origin.y + offsetY),
                w: Int32(entry.node.frame.width),
                h: Int32(entry.node.frame.height),
                isButton: entry.node.role == .button ? 1 : 0))
        }
        windowsAccessibilityNodes = flat.map(\.node)
        WindowsUIA.shared.setTree(hwnd: UInt(bitPattern: hwnd), nodes: nodes)
        // El handler de invocación, una vez: reparte al hosting view que puso el último árbol.
        if NSWindowInterop.uiaInvoke == nil {
            NSWindowInterop.uiaInvoke = { _, id in
                MainActor.assumeIsolated { WindowsUIAInvoke.shared.invoke(id) }
            }
        }
        if NSWindowInterop.uiaGetObject == nil {
            NSWindowInterop.uiaGetObject = { pointer, wparam, lparam in
                atkwin_uia_getobject(pointer, wparam, lparam)
            }
        }
        WindowsUIAInvoke.shared.handler = { [weak self] id in
            self?.invokeWindowsAccessibilityNode(id)
        }
    }

    /// Runs what the element of UIA with `id` does: the press of a control.
    func invokeWindowsAccessibilityNode(_ id: Int) {
        let flat = windowsAccessibilityNodes
        guard id >= 1, flat.indices.contains(id - 1) else { return }
        let node = flat[id - 1]
        guard let action = node.details.actions.first(where: { $0.kind == .press }) ?? node.details.actions.first
        else { return }
        Update.begin()
        action.handler()
        Update.end()
        needsDisplay = true
    }

    /// The ControlType of UIA that means each role of the views.
    private func windowsControlType(of role: _AccessibilityRole) -> Int32 {
        switch role {
        case .button, .disclosure, .colorWell, .date, .menuButton: return 50000
        case .checkBox, .switch, .toggle, .radioButton: return 50002
        case .radioGroup: return 50026
        case .popUpButton: return 50003
        case .link: return 50005
        case .slider: return 50015
        case .stepper: return 50016
        case .textField, .secureField, .textArea: return 50004
        case .staticText, .heading, .columnHeader: return 50020
        case .image: return 50006
        case .list, .table, .scrollArea: return 50008
        case .row, .cell: return 50007
        case .tab: return 50019
        case .tabGroup: return 50018
        case .split, .splitter: return 50032
        case .progress, .busy: return 50012
        case .group, .unknown: return 50026
        }
    }
}

/// Una fila de la lista plana que se sirvió a UIA la última vez.
struct FlatAccessibilityNode {
    var node: _AccessibilityNode
    var parent: Int32
}

/// El hosting view que sirve el árbol, para las invocaciones de UIA.
@MainActor final class WindowsUIAInvoke {
    static let shared = WindowsUIAInvoke()
    var handler: ((Int) -> Void)?
    func invoke(_ id: Int) { handler?(id) }
}
#endif
