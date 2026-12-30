#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// How wide the columns of a table are. The numbers are those of SwiftUI.
@MainActor @Suite(.serialized) struct TableColumnWidthsTests {
    private typealias Limits = TableColumnWidths.Limits

    private struct Entry: Identifiable { let id: Int }

    @Test func theRoomLeftIsSharedInWholePoints() {
        #expect(TableColumnWidths([Limits(), Limits()], in: 321, margin: 16).columns == [136, 136])
        #expect(TableColumnWidths([Limits(), Limits()], in: 318, margin: 6).columns == [145, 144])
    }

    @Test func aColumnThatReachesItsMostLeavesTheRestToTheOthers() {
        let columns = [Limits(width: 60, min: 40, max: 90), Limits(), Limits(width: 100)]
        #expect(TableColumnWidths(columns, in: 485, margin: 16).columns == [90, 165, 164])
    }

    @Test func aFixedColumnKeepsItsWidth() {
        #expect(TableColumnWidths([Limits(width: 50, isFixed: true), Limits(), Limits()], in: 500, margin: 16).columns
                == [50, 192, 192])
    }

    @Test func columnsShrinkALittleBeforeTheTableScrolls() {
        let shrunk = TableColumnWidths([Limits(width: 50, isFixed: true), Limits(), Limits()], in: 305, margin: 16)
        #expect(shrunk.columns == [50, 94, 95] && !shrunk.scrolls)
        let wide = TableColumnWidths([Limits(), Limits()], in: 200, margin: 16)
        #expect(wide.columns == [100, 100] && wide.scrolls && wide.total == 249)
    }

    @Test func aTableWithoutColumnsHasNoWidths() {
        #expect(TableColumnWidths([], in: 200, margin: 16).columns.isEmpty)
    }

    /// Where the texts of a table of two columns begin.
    private func places(_ count: Int, width: Double, height: Double = 200) -> [String: LayoutPoint] {
        let stage = Stage(Table((0..<count).map(Entry.init)) {
            TableColumn("Nombre") { Text("n\($0.id)") }
            TableColumn("Valor") { Text("v\($0.id)") }
        }, width: width, height: height)
        var places: [String: LayoutPoint] = [:]
        for item in stage.hosting.presentedItems {
            if case let .text(string, _, _, _, _, _, _, _, _)? = item.content { places[string] = LayoutPoint(x: item.frame.x, y: item.frame.y) }
        }
        return places
    }

    @Test func headersAreOverTheirColumnsBesideTheBar() throws {
        for count in [2, 40] {
            let places = places(count, width: 320)
            let header = try #require(places["Valor"]), cell = try #require(places["v0"]), first = try #require(places["n0"])
            #expect(abs(header.x - cell.x - 2) < 1.5, "\(count): \(header.x) \(cell.x)")
            #expect(Double(first.x) == 16)
        }
    }

    @Test func rowsAreAtLeast24High() throws {
        let places = places(3, width: 320)
        #expect(Double(try #require(places["n1"]).y - #require(places["n0"]).y) == 24)
    }

    /// Under the last row there are 10 points more to scroll to.
    @Test(.enabled(if: AppKit.NSScroller.preferredScrollerStyle == .legacy)) func theRoomUnderTheRowsCountsForTheBar() throws {
        let whole = places(2, width: 320, height: 91), scrolled = places(2, width: 320, height: 90)
        #expect(Double(try #require(whole["v0"]).x) == 169)
        #expect(Double(try #require(scrolled["v0"]).x) == 161)
    }

    @Test func aTableThatScrollsAcrossIsAsWideAsItsRoom() throws {
        let stage = Stage(HStack(spacing: 0) {
            Table([Entry(id: 0)]) {
                TableColumn("Nombre") { Text("n\($0.id)") }
                TableColumn("Valor") { Text("v\($0.id)") }
            }.frame(width: 200)
            Text("al lado").frame(width: 100, alignment: .leading)
        }, width: 300, height: 200)
        let beside = stage.hosting.presentedItems.first {
            if case .text("al lado", _, _, _, _, _, _, _, _)? = $0.content { true } else { false }
        }
        #expect(Double(try #require(beside).frame.x) == 200)
    }

    private struct Branch: Identifiable { let id: String; var inside: [Branch]? = nil }

    /// Each element is a row of the stack around the group, with its spacing and its alignment.
    @Test func theRowsOfAnOutlineAreThoseOfItsContainer() throws {
        let tree = [Branch(id: "Carpeta", inside: [Branch(id: "x")]), Branch(id: "Notas"), Branch(id: "Otra")]
        let stage = Stage(VStack(alignment: .leading, spacing: 0) {
            OutlineGroup(tree, children: \.inside) { Text($0.id) }
        }, width: 220, height: 160)
        var places: [String: LayoutPoint] = [:]
        for item in stage.hosting.presentedItems {
            if case let .text(string, _, _, _, _, _, _, _, _)? = item.content { places[string] = LayoutPoint(x: item.frame.x, y: item.frame.y) }
        }
        let folder = try #require(places["Carpeta"]), notes = try #require(places["Notas"]), other = try #require(places["Otra"])
        #expect(Double(notes.y - folder.y) == 20 && Double(other.y - notes.y) == 16)
        #expect(Double(notes.x) == 0 && notes.x == other.x)
    }

    @Test func aTableOfFewRowsThatScrollsAcrossStartsAtTheTop() throws {
        let narrow = places(2, width: 200), wide = places(2, width: 320)
        #expect(try #require(narrow["n0"]).y == #require(wide["n0"]).y)
        #expect(Double(try #require(narrow["v0"]).x) == 133)
    }

    @Test func anAppKitViewLooksAsTheSchemeAroundItSays() throws {
        func picker(_ scheme: ColorScheme) throws -> AppKit.NSView {
            let stage = Stage(DatePicker("", selection: .constant(Date(timeIntervalSince1970: 0))).datePickerStyle(.field)
                .environment(\.colorScheme, scheme))
            func find(_ view: AppKit.NSView) -> AppKit.NSView? {
                view is AppKit.NSDatePicker ? view : view.subviews.lazy.compactMap(find).first
            }
            return try #require(find(stage.hosting))
        }
        #expect(try picker(.dark).effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua)
        #expect(try picker(.light).effectiveAppearance.bestMatch(from: [.aqua, .darkAqua]) == .aqua)
    }
}
#endif
