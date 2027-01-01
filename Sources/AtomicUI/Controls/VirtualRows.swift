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

/// Delivers scroll viewport updates directly to `VirtualRows` so enclosing `List` and `Table` bodies
/// do not re-flatten all rows on every scroll step.
final class _VirtualViewportRelay {
    var current = ScrollGeometry()
    var onChange: (() -> Void)?

    func update(_ next: ScrollGeometry) {
        guard shouldUpdateVirtualViewport(from: current, to: next) else { return }
        current = next
        onChange?()
    }
}

/// Unique identity token created each time a parent reconstructs `VirtualRows` with a new `rows` snapshot.
private final class _VirtualRowsToken: Sendable {}

/// Caches prefix-sum row offsets so scrolling a large virtualized list stays O(log N) instead of O(N).
private final class _VirtualRowsLayoutCache<RowID: Hashable> {
    struct Measurement: Equatable {
        let viewportWidth: Double
        let height: Double
    }

    var measurements: [RowID: Measurement] = [:]
    var offsets: [Double] = [0.0]
    var token: _VirtualRowsToken?
    var width: Double = .nan
    var count: Int = -1
    var estimate: Double = .nan
    var offsetsDirty = true

    func ensureOffsets<Rows: RandomAccessCollection>(
        for rows: Rows,
        token: _VirtualRowsToken,
        width: Double,
        estimate: Double,
        id: (Rows.Element) -> RowID
    ) {
        let rowCount = rows.count
        if !offsetsDirty, self.token === token, self.width == width, self.count == rowCount, self.estimate == estimate {
            return
        }
        offsets.removeAll(keepingCapacity: true)
        offsets.reserveCapacity(rowCount + 1)
        offsets.append(0.0)
        if measurements.isEmpty {
            var y = 0.0
            for _ in 0..<rowCount {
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
        self.token = token
        self.width = width
        self.count = rowCount
        self.estimate = estimate
        offsetsDirty = false
    }

    /// Records a measured row height and incrementally shifts cached prefix sums when it changed.
    /// Returns `true` only when the effective height changed and a layout update is needed.
    func record(height: Double, for rowID: RowID, at index: Int, width: Double, estimate: Double) -> Bool {
        let previous = measurements[rowID]
        let next = Measurement(viewportWidth: width, height: height)
        if previous == next { return false }
        let oldHeight = (previous?.viewportWidth == width ? previous?.height : nil) ?? estimate
        measurements[rowID] = next
        let delta = height - oldHeight
        guard abs(delta) >= 0.001 else { return false }
        if !offsetsDirty, self.width == width, index >= 0, index + 1 < offsets.count {
            for i in (index + 1)..<offsets.count {
                offsets[i] += delta
            }
        } else {
            offsetsDirty = true
        }
        return true
    }
}

/// Mounts only the rows around the viewport, with measured heights replacing estimates as rows are visited.
struct VirtualRows<Rows: RandomAccessCollection, RowID: Hashable, Row: View>: _RemoveGlobalActorIsolation, View {
    let rows: Rows
    let viewport: ScrollGeometry
    let viewportRelay: _VirtualViewportRelay?
    var topInset: Double = 0
    var estimate: Double = 24
    let id: (Rows.Element) -> RowID
    let scrollID: (Rows.Element) -> AnyHashable?
    @ViewBuilder let row: (Rows.Element, Int) -> Row
    private let rowsToken = _VirtualRowsToken()
    @State private var viewportRevision: UInt64 = 0
    @State private var layoutRevision: UInt64 = 0
    @State private var cache = _VirtualRowsLayoutCache<RowID>()

    init(
        rows: Rows,
        viewport: ScrollGeometry = ScrollGeometry(),
        viewportRelay: _VirtualViewportRelay? = nil,
        topInset: Double = 0,
        estimate: Double = 24,
        id: @escaping (Rows.Element) -> RowID,
        scrollID: @escaping (Rows.Element) -> AnyHashable?,
        @ViewBuilder row: @escaping (Rows.Element, Int) -> Row
    ) {
        self.rows = rows
        self.viewport = viewport
        self.viewportRelay = viewportRelay
        self.topInset = topInset
        self.estimate = estimate
        self.id = id
        self.scrollID = scrollID
        self.row = row
    }

    var body: some View {
        let _ = viewportRevision
        let _ = layoutRevision
        if let relay = viewportRelay {
            let revision = _viewportRevision
            relay.onChange = { revision.wrappedValue &+= 1 }
        }
        let activeViewport = viewportRelay?.current ?? viewport
        let count = rows.count
        let width = activeViewport.graphicsContainerSize.width
        cache.ensureOffsets(for: rows, token: rowsToken, width: width, estimate: estimate, id: id)
        let offsets = cache.offsets
        let viewportStart = activeViewport.graphicsContentOffset.y
        let viewportEnd = viewportStart + activeViewport.graphicsContainerSize.height
        let from = max(0, min(viewportStart, viewportEnd) - topInset - 120)
        let to = max(from + estimate, max(viewportStart, viewportEnd) - topInset + 120)
        let first = max(0, Self.firstIndex(in: offsets, strictlyGreaterThan: from) - 1)
        let last = min(count, Self.firstIndex(in: offsets, greaterThanOrEqual: to))
        let mounted = first..<max(first, last)
        let visibleRows = mounted.map { index in
            let element = rows[rows.index(rows.startIndex, offsetBy: index)]
            return MountedRow(id: id(element), element: element, index: index)
        }

        // The rows of the Mac's tables are made one after another, and hear that they appear in that order.
        return _ElementsInOrder { VStack(alignment: .leading, spacing: 0) {
            if offsets[first] > 0 { Color.clear.frame(height: offsets[first]).hidden() }
            ForEach(visibleRows) { entry in
                row(entry.element, entry.index)
                    ._scrollTarget(scrollID(entry.element))
                    .onGeometryChange(for: Double.self) {
                        Double($0.size.height)
                    } action: { height in
                        if height.isFinite, height >= 0,
                           cache.record(height: height, for: entry.id, at: entry.index, width: width, estimate: estimate) {
                            layoutRevision &+= 1
                        }
                    }
            }
            if let total = offsets.last, total > offsets[mounted.upperBound] {
                Color.clear.frame(height: total - offsets[mounted.upperBound]).hidden()
            }
        } }
        ._virtualScrollTargets { requested in
            guard let index = rows.firstIndex(where: { scrollID($0) == requested }) else { return nil }
            let offset = rows.distance(from: rows.startIndex, to: index)
            guard !mounted.contains(offset) else { return nil }
            let offsets = cache.offsets
            guard offset + 1 < offsets.count else { return nil }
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
