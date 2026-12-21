import Testing
import AtomicCore
@testable import AtomicUI

@Suite("AccessibilityRotorAndFocusTests")
@MainActor
struct AccessibilityRotorAndFocusTests {

    @Test
    func testAccessibilitySystemRotorCases() {
        let headings = AccessibilitySystemRotor.heading
        let links = AccessibilitySystemRotor.link
        let landmarks = AccessibilitySystemRotor.landmark
        let boldText = AccessibilitySystemRotor.boldText
        let italicText = AccessibilitySystemRotor.italicText
        let underlineText = AccessibilitySystemRotor.underlineText
        let misspelledWords = AccessibilitySystemRotor.misspelledWord
        let images = AccessibilitySystemRotor.image
        let tables = AccessibilitySystemRotor.table
        let lists = AccessibilitySystemRotor.list
        let formControls = AccessibilitySystemRotor.formControl
        let visitedLinks = AccessibilitySystemRotor.visitedLink
        let nonVisitedLinks = AccessibilitySystemRotor.nonVisitedLink

        #expect(headings == .heading)
        #expect(links != headings)
        #expect(landmarks == .landmark)
        #expect(boldText == .boldText)
        #expect(italicText == .italicText)
        #expect(underlineText == .underlineText)
        #expect(misspelledWords == .misspelledWord)
        #expect(images == .image)
        #expect(tables == .table)
        #expect(lists == .list)
        #expect(formControls == .formControl)
        #expect(visitedLinks == .visitedLink)
        #expect(nonVisitedLinks == .nonVisitedLink)
    }

    @Test
    func testAccessibilityRotorContentBuilder() {
        let entry1 = AccessibilityRotorEntry(Text("First"), id: "1")
        let entry2 = AccessibilityRotorEntry(Text("Second"), id: "2")

        let content = AccessibilityRotorContentBuilder.buildBlock(entry1, entry2)
        #expect(content.entries.count == 2)
        #expect(content.entries[0].id == "1")
        #expect(content.entries[1].id == "2")

        let eitherTrue = AccessibilityRotorContentBuilder.buildEither(first: entry1)
        #expect(eitherTrue.entries.count == 1)

        let eitherFalse = AccessibilityRotorContentBuilder.buildEither(second: entry2)
        #expect(eitherFalse.entries.count == 1)

        let optionalSome = AccessibilityRotorContentBuilder.buildOptional(entry1)
        #expect(optionalSome.entries.count == 1)

        let optionalNone = AccessibilityRotorContentBuilder.buildOptional(nil as AccessibilityRotorEntry<String>?)
        #expect(optionalNone.entries.isEmpty)
    }

    @Test
    func testAccessibilityFocusStateBool() {
        struct TestView: View {
            @AccessibilityFocusState var isFocused: Bool

            var body: some View {
                Text("Item")
                    .accessibilityFocused($isFocused)
            }
        }

        let view = TestView()
        #expect(!view.isFocused)
        view.isFocused = true
        #expect(view.isFocused)

        let binding = view.$isFocused
        binding.wrappedValue = false
        #expect(!view.isFocused)
    }

    @Test
    func testAccessibilityFocusStateHashable() {
        enum Field: Hashable {
            case username
            case password
        }

        struct TestForm: View {
            @AccessibilityFocusState var focusedField: Field?

            var body: some View {
                VStack {
                    Text("User").accessibilityFocused($focusedField, equals: .username)
                    Text("Pass").accessibilityFocused($focusedField, equals: .password)
                }
            }
        }

        let form = TestForm()
        #expect(form.focusedField == nil)
        form.focusedField = .username
        #expect(form.focusedField == .username)

        let binding = form.$focusedField
        binding.wrappedValue = .password
        #expect(form.focusedField == .password)
    }
}
