#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@MainActor private struct RotorView: View {
    @Namespace private var words
    var extra = true
    var body: some View {
        HStack {
            Text("uno").accessibilityRotorEntry(id: 1, in: words)
            Text("dos").accessibilityRotorEntry(id: 2, in: words)
            ForEach([5, 6], id: \.self) { Text("fila \($0)") }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("todo")
        .accessibilityRotor("Marcas") {
            AccessibilityRotorEntry("primera", 1, in: words)
            if extra { AccessibilityRotorEntry("segunda", 2, in: words) }
        }
        .accessibilityRotor(.links) {
            ForEach([5, 6], id: \.self) { AccessibilityRotorEntry("enlace \($0)", id: $0) }
        }
    }
}

@MainActor @Suite(.serialized) struct AccessibilityRotorAndFocusTests {
    /// What a person hears going through `rotor`, and the element each entry leads to.
    private func entries(of rotor: NSAccessibilityCustomRotor, _ direction: NSAccessibilityCustomRotor.SearchDirection = .next,
                         filter: String = "") -> [(label: String?, target: String?)] {
        var found: [(String?, String?)] = [], current: NSAccessibilityCustomRotor.ItemResult?
        while found.count < 20 {
            let search = NSAccessibilityCustomRotor.SearchParameters()
            search.currentItem = current
            search.searchDirection = direction
            search.filterString = filter
            guard let result = rotor.itemSearchDelegate?.rotor(rotor, resultFor: search) else { break }
            let target = result.targetElement as AnyObject? as? NSAccessibilityElement
            found.append((result.customLabel, target.map { $0.accessibilityValue() as? String ?? "" }))
            current = result
        }
        return found
    }

    @Test func aRotorGoesThroughTheElementsThatAreItsEntries() throws {
        let screen = AccessibleScreen(RotorView())
        let group = try #require(screen.elements.first)
        #expect(group.accessibilityRole() == .group)
        let rotors = group.accessibilityCustomRotors()
        // The one put last is offered first.
        #expect(rotors.map(\.type) == [.link, .custom])
        #expect(rotors.last?.label == "Marcas")
        let marks = entries(of: rotors[1])
        #expect(marks.map(\.label) == ["primera", "segunda"])
        #expect(marks.map(\.target) == ["uno", "dos"])
        #expect(entries(of: rotors[1], .previous).map(\.label) == ["segunda", "primera"])
        #expect(entries(of: rotors[1], filter: "SEG").map(\.label) == ["segunda"])
        #expect(entries(of: rotors[0]).map(\.label) == ["enlace 5", "enlace 6"])
    }

    @Test func aRotorCanGoThroughTheRangesOfAText() throws {
        let text = "hola mundo hola"
        let ranges = text.ranges(of: "hola")
        let screen = AccessibleScreen(Text(text).accessibilityRotor("Saludos", textRanges: ranges))
        let rotor = try #require(screen.elements.first?.accessibilityCustomRotors().first)
        let search = NSAccessibilityCustomRotor.SearchParameters()
        search.searchDirection = .previous
        let last = try #require(rotor.itemSearchDelegate?.rotor(rotor, resultFor: search))
        #expect(last.targetRange == NSRange(location: 11, length: 4))
        #expect(last.customLabel == "hola")
    }

    @Test func theFocusOfAssistiveTechnologiesIsKeptInTheState() throws {
        enum Field: Hashable { case user, password }
        struct Form: View {
            @AccessibilityFocusState var field: Field?
            @AccessibilityFocusState var isFocused: Bool
            var body: some View {
                Text("usuario").accessibilityFocused($field, equals: .user)
                Text("clave").accessibilityFocused($field, equals: .password)
                Text("otro").accessibilityFocused($isFocused)
                Text("dice \(field == .user ? "usuario" : field == .password ? "clave" : "nada") \(isFocused ? "sí" : "no")")
            }
        }
        let screen = AccessibleScreen(VStack { Form() })
        #expect(screen.outline.last == "AXStaticText =dice nada no")
        try screen.element("clave").setAccessibilityFocused(true)
        screen.settle()
        #expect(screen.outline.last == "AXStaticText =dice clave no")
        #expect(try screen.element("clave").isAccessibilityFocused())
        try screen.element("otro").setAccessibilityFocused(true)
        screen.settle()
        #expect(try screen.element("otro").isAccessibilityFocused())
    }

    @Test func aFocusStateOutsideAViewHasItsFirstValue() {
        struct Plain: View {
            @AccessibilityFocusState var isFocused: Bool
            @AccessibilityFocusState(for: .voiceOver) var spoken: Bool
            var body: some View { Text("a").accessibilityFocused($isFocused).accessibilityFocused($spoken) }
        }
        #expect(!Plain().isFocused)
        #expect(!Plain().spoken)
    }
}
#endif
