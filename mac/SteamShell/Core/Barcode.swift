import Foundation

/// The lines on the stub of the ticket. The same number always gives the same ones; no scanner reads them.
enum Barcode {
    struct Bar: Hashable { let start: Int, thick: Int }

    static func bars(_ number: String, length: Int) -> [Bar] {
        let digits = number.compactMap(\.wholeNumberValue)
        guard !digits.isEmpty else { return [] }
        var bars: [Bar] = [], start = 0, index = 0
        while true {
            let digit = digits[index % digits.count] + index / digits.count
            let thick = 1 + digit % 3
            guard start + thick <= length else { return bars }
            bars.append(Bar(start: start, thick: thick))
            start += thick + 2 + digit % 2
            index += 1
        }
    }
}
