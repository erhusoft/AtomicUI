// What the systems of Apple give and the others do not. Nothing here is compiled for them.
#if !canImport(Darwin)
import Foundation

extension String.StandardComparator {
    /// Foundation has here no comparison that follows the language, so texts are compared by their characters.
    public static var localizedStandard: String.StandardComparator { .lexical }
}

/// The value written in a text. A formatter of another class than these cannot be asked for it.
func _object(_ formatter: Formatter, _ text: String) -> Any? {
    switch formatter {
    case let number as NumberFormatter: number.number(from: text)
    case let date as DateFormatter: date.date(from: text)
    case let date as ISO8601DateFormatter: date.date(from: text)
    default: nil
    }
}
#endif
