#if os(macOS)
import AppKit
import Testing
@_spi(Host) @testable import AtomicUI
@_spi(Host) import AtomicCore

private struct EdgePopover: View {
    // The arrow points at the edge of the anchor that it is given, so the panel opens to the other side of it.
    let edge: Edge?
    let alignLeading: Bool

    var body: some View {
        VStack {
            if edge == .top { Spacer() }
            HStack {
                if !alignLeading { Spacer() }
                Button("Anchor") {}
                    ._anchoredPopover(isPresented: .constant(true), arrowEdge: edge) {
                        VStack(alignment: .leading, spacing: 4) {
                            Text("Popover Title").font(.headline)
                            Text("Details inside popover")
                        }
                    }
                Spacer()
            }
            if edge != .top { Spacer() }
        }
        .padding(edge == .leading || edge == .trailing ? 120 : 12)
    }
}

private struct StyledSheet: View {
    var body: some View {
        Color.clear
            .sheet(isPresented: .constant(true)) {
                VStack(spacing: 8) {
                    Text("Sheet Title").font(.headline)
                    Text("Sheet content")
                }
            }
    }
}

private struct StyledAlert: View {
    var body: some View {
        Color.clear
            .alert("Delete item?", isPresented: .constant(true)) {
                Button("Delete", role: .destructive) {}
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("This action cannot be undone.")
            }
    }
}

@MainActor @Suite(.serialized) struct PopoverSheetAlertParityTests {
    private func calloutPaths<V: View>(in screen: Screen<V>) -> [(description: String, isStroke: Bool, elements: [Path.Segment], frame: LayoutRect)] {
        screen.hosting.presentedItems.compactMap { item in
            guard case let .path(desc, _, _, _, _, isStroke, _, elements)? = item.content,
                  desc == "popover-callout" || desc == "popover-border" else { return nil }
            return (desc, isStroke, elements, LayoutRect(origin: item.frame, size: item.size))
        }
    }

    private func hasShadow<V: View>(in screen: Screen<V>) -> Bool {
        screen.hosting.presentedItems.contains { item in
            if case .beginShadow? = item.content { return true }
            return false
        }
    }

    // The popover a control draws over the window; the public one is the system's on macOS (SystemPopoverTests).
    @Test func drawnPopoverDrawsCalloutArrowBorderAndShadow() throws {
        // The arrow points at the bottom of the anchor, so the panel opens under it with its arrow on top.
        let screen = Screen(EdgePopover(edge: .bottom, alignLeading: false), width: 340, height: 240)
        let paths = calloutPaths(in: screen)
        let fill = try #require(paths.first { $0.description == "popover-callout" && !$0.isStroke })
        let border = try #require(paths.first { $0.description == "popover-border" && $0.isStroke })
        #expect(fill.elements == border.elements)
        #expect(hasShadow(in: screen))

        // Top arrow tip protrudes above the body toward the anchor.
        let anchor = try #require(screen.texts.first { $0.string == "Anchor" })
        let title = try #require(screen.texts.first { $0.string == "Popover Title" })
        let points = fill.elements.compactMap { el -> LayoutPoint? in
            switch el {
            case .move(let p), .line(let p): return p
            default: return nil
            }
        }
        let minY = try #require(points.map(\.y).min())
        // Arrow tip is below the anchor text and above the popover title text.
        #expect(minY > anchor.y)
        #expect(minY < title.y - 10)
    }

    @Test func drawnPopoverSupportsAllFourArrowEdges() throws {
        for edge: Edge in [.top, .bottom, .leading, .trailing] {
            let screen = Screen(EdgePopover(edge: edge, alignLeading: false), width: 420, height: 320)
            let paths = calloutPaths(in: screen)
            let fill = try #require(paths.first { $0.description == "popover-callout" })
            // A rounded rect with an integrated arrow has 1 move + 7 lines + 4 quadCurves + 1 close = 13 elements.
            #expect(fill.elements.count == 13, "Expected 13 path elements for edge \(edge), got \(fill.elements.count)")
        }
    }

    @Test func drawnClampedPopoverKeepsArrowPointingAtAnchor() throws {
        let screen = Screen(EdgePopover(edge: .bottom, alignLeading: true), width: 340, height: 240)
        let anchor = try #require(screen.texts.first { $0.string == "Anchor" })
        let fill = try #require(calloutPaths(in: screen).first { $0.description == "popover-callout" })
        let points = fill.elements.compactMap { el -> LayoutPoint? in
            switch el {
            case .move(let p), .line(let p): return p
            default: return nil
            }
        }
        let tip = try #require(points.min { $0.y < $1.y })
        let panelCenterX = fill.frame.origin.x + fill.frame.width / 2
        // Anchor is near the leading edge, so the arrow tip must be left of the panel center and near the anchor.
        #expect(tip.x < panelCenterX)
        #expect(abs(tip.x - anchor.x) < 40)
    }

    @Test func sheetAndAlertRenderWithShadowAndBorder() throws {
        let sheet = Screen(StyledSheet(), width: 340, height: 260)
        #expect(hasShadow(in: sheet))
        #expect(sheet.hosting.presentedItems.contains {
            if case .strokeRoundedRect? = $0.content { return true }
            return false
        })

        let alert = Screen(StyledAlert(), width: 340, height: 260)
        #expect(hasShadow(in: alert))
        // Alert buttons have rounded pill backgrounds in addition to the alert card.
        let roundedFills = alert.hosting.presentedItems.filter {
            if case .roundedRect? = $0.content { return true }
            return false
        }
        #expect(roundedFills.count >= 3)
    }
}
#endif
