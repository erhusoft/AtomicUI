#if canImport(AppKit)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

/// What the AppKit controls inside the views are told, and the panels beside each other.
@MainActor @Suite(.serialized) struct HostedControlTests {
    private func all<V: AppKit.NSView>(_ type: V.Type, in view: AppKit.NSView) -> [V] {
        view.subviews.flatMap { ($0 as? V).map { [$0] } ?? [] + all(type, in: $0) }
    }

    @Test func aControlIsDisabledAndSmallAsItsEnvironmentSays() throws {
        let stage = Stage(DatePicker("Fecha", selection: .constant(Date(timeIntervalSince1970: 0)))
            .datePickerStyle(.field).controlSize(.small).disabled(true))
        let picker = try #require(all(AppKit.NSDatePicker.self, in: stage.hosting).first)
        #expect(!picker.isEnabled)
        #expect(picker.controlSize == .small)
    }

    @Test func aControlIsTitledByTheTextOfItsLabel() throws {
        let stage = Stage(DatePicker("Fecha", selection: .constant(Date(timeIntervalSince1970: 0))).datePickerStyle(.field))
        let cell = try #require(all(AppKit.NSDatePicker.self, in: stage.hosting).first?.cell)
        // It is told when the elements are asked for.
        _ = stage.hosting.accessibilityChildren()
        let title = cell.accessibilityTitleUIElement() as? NSAccessibilityProtocol
        #expect(title?.accessibilityValue() as? String == "Fecha")
    }

    @Test func aControlWhoseLabelIsHiddenSaysItItself() throws {
        let stage = Stage(DatePicker("Fecha", selection: .constant(Date(timeIntervalSince1970: 0))).datePickerStyle(.field).labelsHidden())
        let picker = try #require(all(AppKit.NSDatePicker.self, in: stage.hosting).first)
        _ = stage.hosting.accessibilityChildren()
        #expect(picker.accessibilityLabel() == "Fecha")
    }

    /// The lines between the panels of a split view.
    private func dividers(_ stage: Stage) -> [DisplayListItem] {
        stage.hosting.presentedItems.filter {
            if case .fillRect? = $0.content { $0.size.width == 1 && $0.size.height > 20 } else { false }
        }
    }

    @Test func theDividerOfASplitViewIsAsLongAsIt() throws {
        let stage = Stage(HSplitView { Color.clear; Color.clear }, width: 300, height: 260)
        let line = try #require(dividers(stage).first)
        #expect(line.frame.y == 0 && line.size.height == 260)
        #expect(line.frame.x > 140 && line.frame.x < 160)
    }

    @Test func aSidebarStartsAt140Points() throws {
        let stage = Stage(NavigationSplitView { Color.clear } detail: { Color.clear }, width: 600, height: 260)
        let line = try #require(dividers(stage).first)
        #expect(line.frame.x == 140)
    }

    @Test func aListInsideASplitViewSettles() {
        let stage = Stage(HSplitView { List(0..<60, id: \.self) { Text("Fila \($0)") }; Text("Detalle") }, width: 400, height: 200)
        let before = stage.hosting.presentedItems.map(\.frame)
        stage.settle()
        #expect(stage.hosting.presentedItems.map(\.frame) == before)
        #expect(stage.strings.contains("Fila 0") && !stage.strings.contains("Fila 59"))
    }

    @Test func scrollToLeavesTheTargetInSight() async throws {
        struct Jump: View {
            var body: some View {
                ScrollViewReader { proxy in
                    ScrollView {
                        VStack(spacing: 0) { ForEach(0..<40, id: \.self) { Text("Fila \($0)").frame(height: 20) } }
                    }
                    .safeAreaInset(edge: .bottom, spacing: 0) { Color.red.frame(height: 40) }
                    .onAppear { proxy.scrollTo(30, anchor: .bottom) }
                }
            }
        }
        let stage = Stage(Jump(), width: 200, height: 200)
        func place() -> Double? {
            stage.hosting.presentedItems.last { if case .text("Fila 30", _, _, _, _, _, _, _, _)? = $0.content { true } else { false } }
                .map { $0.frame.y + $0.size.height }
        }
        try await stage.wait { place().map { $0 <= 200 } ?? false }
        // The bar below covers from 160 on.
        let bottom = try #require(place())
        #expect(bottom <= 160 && bottom > 130)
    }

    @Test func aGroupedFormHasItsOwnColors() {
        func color(_ scheme: ColorScheme) -> [Double] {
            let stage = Stage(Form { Text("a") }.formStyle(.grouped).environment(\.colorScheme, scheme))
            return stage.hosting.presentedItems.compactMap { item -> Double? in
                guard case let .fillRect(red, _, _, alpha)? = item.content, alpha == 1, item.size.width >= 300 else { return nil }
                return (red * 255).rounded()
            }
        }
        #expect(color(.light).contains(246))
        #expect(color(.dark).contains(40))
    }
}
#endif
