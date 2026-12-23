#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct Tag: Identifiable, Hashable { let id: Int, name: String }

@MainActor @Suite(.serialized) struct SearchAndSuggestionsTests {
    private struct Field: View {
        @State var text = ""

        var body: some View {
            VStack(spacing: 20) {
                TextField("city", text: $text)
                    .textInputSuggestions {
                        ForEach(["Lima", "Lisboa", "Paris"].filter { text.isEmpty || $0.hasPrefix(text) }, id: \.self) { city in
                            Text(city).textInputCompletion(city)
                        }
                    }
                Text("is \(text)")
            }
            .padding()
        }
    }

    @Test func aFieldSuggestsAndTheKeysChoose() throws {
        let stage = Stage(Field(), isShown: true)
        defer { stage.close() }
        #expect(stage.suggestions == nil)
        try stage.type("\t")
        try stage.type("Li")
        #expect(stage.suggestions == ["Lima", "Lisboa"])
        // Return without a chosen one leaves what was typed.
        try stage.press(.downArrow)
        try stage.press(.downArrow)
        try stage.press(.return)
        #expect(stage.strings.contains("is Lisboa") && stage.suggestions == nil)
    }

    @Test func escapePutsTheSuggestionsAwayUntilMoreIsTyped() throws {
        let stage = Stage(Field(), isShown: true)
        defer { stage.close() }
        try stage.type("\t")
        try stage.type("L")
        #expect(stage.suggestions?.count == 2)
        try stage.press(.escape)
        #expect(stage.suggestions == nil && stage.strings.contains("is L"))
        try stage.type("i")
        #expect(stage.suggestions?.count == 2)
    }

    private struct Tagged: View {
        @State var text = ""
        @State var tags = [Tag(id: 1, name: "red")]
        @State var offered = [Tag(id: 2, name: "blue"), Tag(id: 3, name: "green")]

        var body: some View {
            Text("text \(text) tags \(tags.map(\.name).joined(separator: ","))")
                .searchable(text: $text, tokens: $tags, suggestedTokens: $offered, placement: .sidebar) { Text($0.name) }
        }
    }

    @Test func theTokensOfASearchAreAddedAndTakenAway() throws {
        // In a sidebar, so that the field is in the same view.
        let stage = Stage(Tagged().environment(\._isInSidebar, true), isShown: true)
        defer { stage.close() }
        #expect(stage.strings.contains("red") && stage.strings.contains("text  tags red"))
        try stage.type("\t")
        #expect(stage.suggestions == ["blue", "green"])
        try stage.press(.downArrow)
        try stage.press(.return)
        #expect(stage.strings.contains("text  tags red,blue"))
        try stage.press(.delete)
        try stage.press(.delete)
        #expect(stage.strings.contains("text  tags "))
        try stage.type("x")
        try stage.press(.delete)
        #expect(stage.strings.contains("text  tags "))
    }

    private struct Presented: View {
        @State var text = ""
        @State var isPresented = false

        var body: some View {
            VStack {
                Text(isPresented ? "searching" : "idle")
                Text("start")._onPress { isPresented = true }
            }
            .searchable(text: $text, isPresented: $isPresented, placement: .sidebar)
        }
    }

    @Test func aSearchFollowsItsBindingBothWays() throws {
        let stage = Stage(Presented().environment(\._isInSidebar, true))
        #expect(stage.strings.contains("idle"))
        try stage.click("start")
        stage.settle()
        #expect(stage.strings.contains("searching") && stage.hosting.graphHost?.keyboardRegion != nil)
        try stage.type("ab")
        #expect(stage.strings.contains("ab"))
    }

    private struct Suggested: View {
        @State var text = ""
        let hides: Bool

        var body: some View {
            Text("text \(text)")
                .searchable(text: $text, placement: .sidebar)
                .searchSuggestions { Text("one").searchCompletion("one"); Text("two").searchCompletion("two") }
                .searchSuggestions(hides ? .hidden : .automatic, for: .menu)
        }
    }

    @Test(arguments: [false, true]) func theSuggestionsOfASearchCanBeHidden(hides: Bool) throws {
        let stage = Stage(Suggested(hides: hides).environment(\._isInSidebar, true), isShown: true)
        defer { stage.close() }
        try stage.type("\t")
        #expect(stage.suggestions == (hides ? nil : ["one", "two"]))
    }

    @Test func aClickActivatesTheWindowAndWorksWhereItIsAllowed() throws {
        let stage = Stage(VStack(spacing: 0) {
            Color.red.frame(height: 100).onTapGesture {}.allowsWindowActivationEvents(true)
            Color.blue.frame(height: 100).onTapGesture {}
        }, width: 200, height: 200)
        func takes(_ y: Double) throws -> Bool {
            let place = stage.hosting.convert(NSPoint(x: 50, y: y), to: nil)
            return stage.hosting.acceptsFirstMouse(for: try #require(NSEvent.mouseEvent(
                with: .leftMouseDown, location: place, modifierFlags: [], timestamp: 0, windowNumber: stage.window.windowNumber,
                context: nil, eventNumber: 0, clickCount: 1, pressure: 1)))
        }
        #expect(try takes(50) && !takes(150))
    }
}
#endif
