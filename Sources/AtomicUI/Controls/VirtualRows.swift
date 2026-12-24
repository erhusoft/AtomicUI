import Foundation
import struct AtomicGraphics.CGSize
import struct AtomicGraphics.CGPoint
@_spi(Host) import AtomicCore

/// Returns whether a scroll viewport change is large enough to require remounting virtual rows.
/// Because `VirtualRows` keeps a 120 pt overscan buffer above and below the viewport, skipping
/// sub-threshold scroll offsets avoids rebuilding the row list on every pixel of scrolling.
func shouldUpdateVirtualViewport(
    from old: ScrollGeometry,
    to new: ScrollGeometry,
    threshold: Double = 48
) -> Bool {
    if old.graphicsContainerSize != new.graphicsContainerSize { return true }
    if old.graphicsContentSize != new.graphicsContentSize { return true }
    if abs(old.graphicsContentOffset.y - new.graphicsContentOffset.y) >= threshold { return true }
    if abs(old.graphicsContentOffset.x - new.graphicsContentOffset.x) >= threshold { return true }
    if new.graphicsContentOffset.y <= 0 && old.graphicsContentOffset.y > 0 { return true }
    let maxY = max(0, new.graphicsContentSize.height - new.graphicsContainerSize.height)
    if new.graphicsContentOffset.y >= maxY - 1 && old.graphicsContentOffset.y != new.graphicsContentOffset.y { return true }
    return false
}

/// Mounts only the rows around the viewport, with measured heights replacing estimates as rows are visited.
struct VirtualRows<Rows: RandomAccessCollection, RowID: Hashable, Row: View>: _RemoveGlobalActorIsolation, View {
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
        let count = rows.count
        var offsets = [0.0]
        offsets.reserveCapacity(count + 1)
        let width = viewport.graphicsContainerSize.width
        if measurements.isEmpty {
            var y = 0.0
            for _ in 0..<count {
                y += estimate
                offsets.append(y)
            }
        } else {
            var y = 0.0
            for element in rows {
                let measurement = measurements[id(element)]
                let height = measurement?.viewportWidth == width ? measurement?.height ?? estimate : estimate
                y += height
                offsets.append(y)
            }
        }
        let viewportStart = viewport.graphicsContentOffset.y
        let viewportEnd = viewportStart + viewport.graphicsContainerSize.height
        let from = max(0, min(viewportStart, viewportEnd) - topInset - 120)
        let to = max(from + estimate, max(viewportStart, viewportEnd) - topInset + 120)
        let first = max(0, Self.firstIndex(in: offsets, strictlyGreaterThan: from) - 1)
        let last = min(count, Self.firstIndex(in: offsets, greaterThanOrEqual: to))
        let mounted = first..<max(first, last)
        let visibleRows = mounted.map { index in
            let element = rows[rows.index(rows.startIndex, offsetBy: index)]
            return MountedRow(id: id(element), element: element, index: index)
        }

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
            return LayoutRect(x: 0, y: offsets[offset], width: width,
                              height: offsets[offset + 1] - offsets[offset])
        }
    }

    private static func firstIndex(in sorted: [Double], strictlyGreaterThan target: Double) -> Int {
        var low = 0
        var high = sorted.count
        while low < high {
            let mid = (low + high) / 2
            if sorted[mid] <= target { low = mid + 1 } else { high = mid }
        }
        return low
    }

    private static func firstIndex(in sorted: [Double], greaterThanOrEqual target: Double) -> Int {
        var low = 0
        var high = sorted.count
        while low < high {
            let mid = (low + high) / 2
            if sorted[mid] < target { low = mid + 1 } else { high = mid }
        }
        return low
    }

    private struct MountedRow: Identifiable {
        let id: RowID
        let element: Rows.Element
        let index: Int
    }
}
