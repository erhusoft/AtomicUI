import Testing
@testable import AtomicUI

@Suite
@MainActor
struct SectionSubviewsTests {
    @Test func sectionsSplitTheirHeaderContentAndFooter() {
        let content = TupleView((
            Text("Loose"),
            Section {
                Text("One")
                Text("Two")
            } header: {
                Text("Header")
            } footer: {
                Text("Footer")
            }
        ))
        let sections = ForEach(sections: content) { _ in EmptyView() }.data
        #expect(sections.count == 2)
        #expect(sections.map(\.content.count) == [1, 2])
        #expect(sections[1].header.count == 1 && sections[1].footer.count == 1)
        #expect(ForEach(subviews: content) { $0 }.data.count == 3)
    }
}
