/// How wide the columns of a table are [O, measured in SwiftUI with tables of several widths and columns].
///
/// Each column begins with the width it asks for, 100 points if it says none. The room left is shared in equal parts by
/// those that can grow. When a little is missing, less than the margin after the last one, they shrink in the same way.
/// When more is, they keep their widths and the table scrolls across.
struct TableColumnWidths: Equatable {
    struct Limits: Equatable {
        /// The width the column asks for.
        var ideal: Double
        var least: Double, most: Double

        init(width: CGFloat? = nil, min least: CGFloat? = nil, max most: CGFloat? = nil, isFixed: Bool = false) {
            self.least = least.map { Double($0) } ?? 0
            self.most = most.map { Double($0) } ?? .infinity
            ideal = Swift.min(Swift.max(width.map { Double($0) } ?? 100, self.least), self.most)
            if isFixed { (self.least, self.most) = (ideal, ideal) }
        }
    }

    /// The room between the contents of two columns.
    static let spacing = 17.0

    let columns: [Double]
    /// How wide the table is with the room before the first column and after the last one.
    let total: Double
    /// Whether the columns do not fit in the table.
    let scrolls: Bool

    /// `margin` is the room before the first column and after the last one.
    init(_ limits: [Limits], in width: Double, margin: Double) {
        var columns = limits.map(\.ideal)
        let around = 2 * margin + Self.spacing * Double(max(0, limits.count - 1))
        var spare = width - around - columns.reduce(0, +)
        scrolls = spare < 0 && -spare >= margin
        while !scrolls, spare != 0 {
            let isGrowing = spare > 0
            let open = columns.indices.filter { isGrowing ? columns[$0] < limits[$0].most : columns[$0] > limits[$0].least }
            guard !open.isEmpty else { break }
            let before = spare
            for (place, index) in open.enumerated() {
                // Whole points, the first ones taking what is left over.
                let part = (spare / Double(open.count - place)).rounded(.awayFromZero)
                let next = min(max(columns[index] + part, limits[index].least), limits[index].most)
                spare -= next - columns[index]
                columns[index] = next
            }
            guard spare != before else { break }
        }
        self.columns = columns
        total = columns.reduce(around, +)
    }
}
