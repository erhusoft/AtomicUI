@_spi(Host) import AtomicCore
import AtomicRender

/// Measures text the way AtomicRender draws it: the same font, attributes, lines and ellipsis.
struct SystemTextMeasurer: PlatformTextMeasurer {
    func size(of text: Text, proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room
        let size = RenderTextMeasures.of(text.renderText).measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
    }

    func spacing(of text: Text) -> TextSpacing? {
        let text = text.renderText
        guard !text.string.isEmpty else { return TextSpacing(above: 0, below: 0) }
        let spacing = RenderTextMeasures.of(text).spacing
        return TextSpacing(above: spacing.above, below: spacing.below, leading: spacing.leading)
    }

    func capHeight(of font: Font?) -> Double? {
        RenderTextMeasures.capHeight(of: Text(verbatim: "").font(font).renderText)
    }

    func fieldLineHeight(of font: Font?, isIdeal: Bool) -> Double? {
        RenderTextMeasures.fieldLineHeight(of: Text(verbatim: "").font(font).renderText, isIdeal: isIdeal)
    }

    func baselines(of text: Text, width: Double) -> (first: Double, last: Double)? {
        RenderTextMeasures.of(text.renderText).measure(width: max(1, width)).baselines
    }

    func prepared(_ text: Text) -> (any PreparedText)? { SystemPreparedText(text.renderText) }

    func lines(of text: RenderText, in size: LayoutSize) -> RenderTextLines {
        .of(text, width: Double(size.width), height: Double(size.height))
    }
}

private final class SystemPreparedText: PreparedText {
    private let measures: RenderTextMeasures
    let spacing: TextSpacing?

    init(_ text: RenderText) {
        measures = .of(text)
        if text.string.isEmpty {
            spacing = TextSpacing(above: 0, below: 0)
        } else {
            let given = measures.spacing
            spacing = TextSpacing(above: given.above, below: given.below, leading: given.leading)
        }
    }

    func size(proposal: ProposedLayoutSize) -> LayoutSize {
        let room = proposal.room
        let size = measures.measure(width: room.width, height: room.height).size
        return LayoutSize(width: Double(size.width), height: Double(size.height))
    }

    func baselines(in size: LayoutSize) -> (first: Double, last: Double)? {
        measures.measure(width: max(0, size.width), height: size.height).baselines
    }
}

private extension ProposedLayoutSize {
    /// What limits a text: nothing does where there is no end of room.
    var room: (width: Double?, height: Double?) {
        (width.flatMap { $0.isFinite ? max(0, $0) : nil }, height.flatMap { $0.isFinite ? max(0, $0) : nil })
    }
}
