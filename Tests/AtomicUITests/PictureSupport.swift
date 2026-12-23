@_spi(Host) @testable import AtomicCore

extension [DisplayListItem] {
    /// The items with those that the canvases among them drew, where they are drawn, in place of the canvases.
    var withPicturesOpened: [DisplayListItem] {
        flatMap { item -> [DisplayListItem] in
            guard case .picture(let picture)? = item.content else { return [item] }
            return picture.items.moved(x: item.frame.x, y: item.frame.y).withPicturesOpened
        }
    }
}
