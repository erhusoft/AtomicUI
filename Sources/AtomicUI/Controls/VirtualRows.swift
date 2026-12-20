import Foundation
@_spi(Host) import AtomicCore

/// Mounts only the rows around the viewport, with measured heights replacing estimates as rows are visited.
struct VirtualRows<Rows: RandomAccessCollection, RowID: Hashable, Row: View>: View {
    let rows: Rows
    let viewport: ScrollGeometry
    var topInset: Double = 0
    var estimate: Double = 24
    let id: (Rows.Element) -> RowID
    let scrollID: (Rows.Element) -> AnyHashable?
    @ViewBuilder let row: (Rows.Element, Int) -> Row
    @State private var measurements: [RowID: Measurement] = [:]

    private struct Measurement: Equatable {
        let viewportWidth: Double
        let height: Double
    }

    var body: some View {
        var offsets = [0.0]
        offsets.reserveCapacity(rows.count + 1)
        let width = viewport.containerSize.width
        for element in rows {
            let measurement = measurements[id(element)]
            let height = measurement?.viewportWidth == width ? measurement?.height ?? estimate : estimate
            offsets.append(offsets.last! + height)
        }
        let visible = viewport.visibleRect
        let from = max(0, visible.minY - topInset - 120)
        let to = max(from + estimate, visible.maxY - topInset + 120)
        let first = max(0, offsets.firstIndex { $0 > from }.map { $0 - 1 } ?? rows.count)
        let last = offsets.firstIndex { $0 >= to } ?? rows.count
        let visibleRows = (first..<max(first, last)).map { index in
            let element = rows[rows.index(rows.startIndex, offsetBy: index)]
            return MountedRow(id: id(element), element: element, index: index)
        }
        let mounted = first..<max(first, last)

        return VStack(alignment: .leading, spacing: 0) {
            if offsets[first] > 0 { Color.clear.frame(height: offsets[first]).hidden() }
            ForEach(visibleRows) { entry in
                row(entry.element, entry.index)
                    ._scrollTarget(scrollID(entry.element))
                    .onGeometryChange(for: Measurement.self) {
                        Measurement(viewportWidth: width, height: $0.size.height)
                    } action: { size in
                        if size.height.isFinite, size.height >= 0, measurements[entry.id] != size {
                            measurements[entry.id] = size
                        }
                    }
            }
            if let total = offsets.last, total > offsets[mounted.upperBound] {
                Color.clear.frame(height: total - offsets[mounted.upperBound]).hidden()
            }
        }
        ._virtualScrollTargets { requested in
            guard let index = rows.firstIndex(where: { scrollID($0) == requested }) else { return nil }
            let offset = rows.distance(from: rows.startIndex, to: index)
            guard !mounted.contains(offset) else { return nil }
            return LayoutRect(x: 0, y: offsets[offset], width: viewport.containerSize.width,
                              height: offsets[offset + 1] - offsets[offset])
        }
    }

    private struct MountedRow: Identifiable {
        let id: RowID
        let element: Rows.Element
        let index: Int
    }
}
