import Testing
import AtomicGraph
import AppKit
@_spi(Host) @testable import AtomicCore
@_spi(Host) @testable import AtomicUI

@Suite(.serialized) struct TextMeasurementTests {
    @MainActor
    private func texts<V: View>(_ view: V) -> [(String, NSRect)] {
        let hosting = NSHostingView(rootView: view)
        hosting.frame = NSRect(x: 0, y: 0, width: 300, height: 200)
        hosting.layout()
        guard let output = hosting.currentDisplayListOutput,
              let list = hosting.graphHost?.readWeakRootOutput(output) else { return [] }
        return list.items.compactMap {
            guard case let .text(string, _, _, _, _, _, _, _, _)? = $0.content else { return nil }
            return (string, NSRect(x: $0.frame.x, y: $0.frame.y, width: $0.size.width, height: $0.size.height))
        }
    }

    @MainActor
    @Test func aTextIsAsWideAsItIsDrawn() throws {
        for (view, font) in [
            (Text("Wide WWW iii"), NSFont.systemFont(ofSize: NSFont.systemFontSize)),
            (Text("Wide WWW iii").bold(), NSFont.systemFont(ofSize: NSFont.systemFontSize, weight: .bold)),
            (Text("Wide WWW iii").font(.system(size: 30)), NSFont.systemFont(ofSize: 30)),
        ] {
            let width = try #require(texts(view).first).1.width
            let drawn = ("Wide WWW iii" as NSString).size(withAttributes: [.font: font]).width
            #expect(abs(width - drawn) < 1.5)
        }
    }

    @MainActor
    @Test func kerningAndWeightWidenTheMeasuredText() throws {
        let plain = try #require(texts(Text("hola mundo")).first).1.width
        let kerned = try #require(texts(Text("hola mundo").kerning(2)).first).1.width
        let heavy = try #require(texts(Text("hola mundo").fontWeight(.black)).first).1.width
        #expect(kerned >= plain + 18)
        #expect(heavy > plain)
    }

    @MainActor
    @Test func aTextWithAMinimumScaleFactorShrinksToFitItsWidth() throws {
        let long = "una frase larga en poco sitio"
        let plain = try #require(texts(Text(long).font(.system(size: 20)).lineLimit(1).frame(width: 120)).first).1
        let shrunk = try #require(texts(Text(long).font(.system(size: 20)).lineLimit(1).minimumScaleFactor(0.4)
            .frame(width: 120)).first).1
        #expect(plain.width <= 120 && shrunk.width <= 120)
        // Smaller letters take a shorter line.
        #expect(shrunk.height < plain.height - 3)
    }

    @MainActor
    @Test func aLineLimitKeepsATextToItsLines() throws {
        let long = "una frase bastante larga que ocupa varias lineas cuando es estrecha"
        let free = try #require(texts(Text(long).frame(width: 80)).first).1
        let capped = try #require(texts(Text(long).lineLimit(1).frame(width: 80)).first).1
        let spaced = try #require(texts(Text(long).lineSpacing(10).frame(width: 80)).first).1
        #expect(free.height > capped.height * 2)
        #expect(capped.width <= 80)
        #expect(spaced.height > free.height + 10)
    }

    @MainActor
    @Test func aTitleWithoutPromptIsShownInsideTheEmptyField() throws {
        let drawn = texts(TextField("Search components…", text: .constant("")).frame(width: 150))
        let titles = drawn.filter { $0.0 == "Search components…" }
        #expect(titles.count == 1)
        let title = try #require(titles.first).1
        #expect(title.height < 24)
    }

    @MainActor
    @Test func theLabelOfATextFieldDoesNotCoverWhatIsTyped() throws {
        let drawn = texts(TextField("Name", text: .constant("Ana"), prompt: Text("Your name")))
        let label = try #require(drawn.first { $0.0 == "Name" }).1
        let typed = try #require(drawn.first { $0.0 == "Ana" }).1
        let width = ("Name" as NSString).size(withAttributes: [.font: NSFont.systemFont(ofSize: NSFont.systemFontSize)]).width
        #expect(typed.minX >= label.minX + width + 7)
    }
}
