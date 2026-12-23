#if os(macOS)
import AppKit
import Testing
@_spi(Host) import AtomicCore
@_spi(Host) @testable import AtomicUI

private struct ScrollPositionScene: View {
    @State private var position = ScrollPosition.topLeading

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                VStack(spacing: 0) {
                    ForEach(0..<8, id: \.self) { row in
                        Text("Row \(row)").frame(width: 120, height: 40)
                    }
                }
            }
            .frame(width: 120, height: 80)
            .scrollPosition($position, anchor: .top)
            Button("To row five") { position.scrollTo(id: 5) }
            Text(position.isPositionedByUser ? "User" : "Program")
        }
    }
}

private struct GeometryChangeScene: View {
    @State private var change = "Unchanged"

    var body: some View {
        VStack(spacing: 0) {
            ScrollView(showsIndicators: false) {
                Color.red.frame(width: 120, height: 300)
            }
            .frame(width: 120, height: 80)
            .onScrollGeometryChange(for: Int.self, of: { Int($0.contentOffset.y) / 20 }) { old, new in
                change = "\(old) to \(new)"
            }
            Text(change)
        }
    }
}

@MainActor @Suite(.serialized) struct GeometryModifierDrawingTests {
    @Test func scrollPositionRevealsAnIDAndReportsUserScrolling() throws {
        let screen = Screen(ScrollPositionScene(), width: 120, height: 140)
        #expect(screen.strings.contains("Row 0"))
        #expect(!screen.strings.contains("Row 5"))
        try screen.click("To row five")
        #expect(screen.strings.contains("Row 5"))
        #expect(!screen.strings.contains("Row 0"))
        screen.scroll(y: -40, at: (60, 35))
        #expect(screen.strings.contains("User"))
        #expect(screen.strings.contains("Row 6"))
    }

    @Test func onScrollGeometryChangeComparesTheTransformedValues() {
        let screen = Screen(GeometryChangeScene(), width: 120, height: 110)
        // It is told the first value twice, as SwiftUI does.
        #expect(screen.strings.contains("0 to 0"))
        screen.scroll(y: -10, at: (60, 30))
        screen.settle()
        #expect(screen.strings.contains("0 to 0"))
        screen.scroll(y: -35, at: (60, 30))
        screen.settle()
        #expect(screen.strings.contains("0 to 2"))
    }

    @Test func pagingScrollTargetBehaviorRestsOnAPageBoundary() throws {
        let screen = Screen(ScrollView(showsIndicators: false) {
            VStack(spacing: 0) {
                ForEach(0..<4, id: \.self) { row in
                    Text("Page \(row)").frame(width: 100, height: 80)
                }
            }
        }.scrollTargetBehavior(.paging).frame(width: 100, height: 80), width: 100, height: 80)
        let initial = try #require(screen.texts.first { $0.string == "Page 0" })
        screen.scroll(y: -50, at: (50, 40))
        let next = try #require(screen.texts.first { $0.string == "Page 1" })
        #expect(next.y == initial.y)
        #expect(!screen.strings.contains("Page 0"))
    }

    @Test func aNamedCoordinateSpaceMeasuresRelativeToItsNearestAncestor() {
        let screen = Screen(VStack(spacing: 0) {
            Color.clear.frame(width: 100, height: 20)
            VStack(spacing: 0) {
                Color.clear.frame(width: 100, height: 30)
                GeometryReader { proxy in
                    let local = proxy.frame(in: .local).origin.y
                    let named = proxy.frame(in: .named("section")).origin.y
                    let global = proxy.frame(in: .global).origin.y
                    Text("\(Int(local))/\(Int(named))/\(Int(global))")
                }.frame(width: 100, height: 30)
            }.coordinateSpace(.named("section"))
        }, width: 100, height: 80)
        screen.settle()
        #expect(screen.strings == ["0/30/50"])
    }
}
#endif
