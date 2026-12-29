import Foundation

enum Direction { case up, down, left, right }

/// Moving through cards that lie in rows.
enum CardGrid {
    static func columns(width: Double, card: Double, gap: Double) -> Int {
        max(1, Int((width + gap) / (card + gap)))
    }

    /// How many rows things of one width need.
    static func rows(count: Int, width: Double, step: Double) -> (perRow: Int, rows: Int) {
        let perRow = max(1, Int(width / step))
        return (perRow, max(1, (count + perRow - 1) / perRow))
    }

    /// The card next to the chosen one, nil at the edge. Down into a shorter last row goes to its last card.
    static func next(from index: Int, count: Int, columns: Int, _ direction: Direction) -> Int? {
        let target: Int
        switch direction {
        case .left: target = index - 1
        case .right: target = index + 1
        case .up: target = index - columns
        case .down:
            let lastRow = (count - 1) / columns
            guard index / columns < lastRow else { return nil }
            target = min(index + columns, count - 1)
        }
        return (0..<count).contains(target) ? target : nil
    }
}
