import Foundation

/// A picture made of dots. Each value says how bright the dot is, from 0 to 1.
struct DotImage: Hashable, Sendable {
    let cols: Int
    let rows: Int
    let values: [Double]
    /// a photo turns into ink on paper in the light theme; a drawn scene already is
    let photo: Bool

    /// Stretches the brightness, so that a dark picture still shows something.
    static func photo(cols: Int, rows: Int, gray: [UInt8]) -> DotImage {
        let sorted = gray.sorted()
        guard let low = sorted.isEmpty ? nil : Double(sorted[sorted.count / 50]) else {
            return DotImage(cols: 0, rows: 0, values: [], photo: true)
        }
        let high = Double(sorted[sorted.count - 1 - sorted.count / 50])
        let range = max(high - low, 24)
        return DotImage(cols: cols, rows: rows,
                        values: gray.map { min(max((Double($0) - low) / range, 0), 1) }, photo: true)
    }

    /// A night scene for a game without a picture; the same game always gets the same one.
    static func scene(seed: Int) -> DotImage {
        let cols = 80, rows = 24
        let phase = Double(abs(seed % 997))
        let sprite = Sprite.all[abs(seed) % Sprite.all.count]
        var values = [Double](repeating: 0.05, count: cols * rows)
        for y in 0..<rows {
            for x in 0..<cols {
                let hill: Double = 2 * sin((Double(x) + phase) / 6.5)
                let bump: Double = 1.5 * sin((Double(x) + phase * 3) / 3)
                let ground: Double = 18 + hill + bump
                let angle: Double = Double(x) * 25.8 + Double(y) * 156.4 + phase
                let noise: Double = abs(sin(angle) * 43758.5)
                let random = noise - noise.rounded(.down)
                let depth = Double(y) - ground
                if depth > 0, depth < 1.1 || random > 0.55 {
                    values[y * cols + x] = 0.5
                } else if random > 0.985 {
                    values[y * cols + x] = 0.5
                }
            }
        }
        for (y, row) in sprite.enumerated() {
            for (x, sign) in row.enumerated() where sign == "#" { values[(y + 3) * cols + x + 34] = 1 }
        }
        return DotImage(cols: cols, rows: rows, values: values, photo: false)
    }
}

/// Small drawings, 12 by 12.
enum Sprite {
    static let all: [[String]] = [mail, submarine, tree, lighthouse, train, moth, key, moon]

    static let mail = lines("............|............|############|##........##|#.#......#.#|#..#....#..#|#...####...#|#..........#|#..........#|############|............|............")
    static let submarine = lines("............|.....##.....|.....#......|....####....|....####....|.##########.|####.##.####|####.##.####|.##########.|............|............|............")
    static let tree = lines("....####....|..########..|.##########.|.###.####.#.|.##########.|..########..|....####....|.....##.....|.....##.#...|.....###....|.....##.....|....####....")
    static let lighthouse = lines(".....##.....|....####....|#...#..#...#|.##.#..#.##.|....####....|.....##.....|....####....|....#..#....|....####....|...#....#...|...######...|..########..")
    static let train = lines("............|..##........|..##...#####|..##...#...#|.#######...#|.###########|.###########|.###########|############|..##..##.##.|..##..##.##.|............")
    static let moth = lines("..#......#..|...#....#...|##..####..##|###..##..###|####.##.####|.##########.|..###..###..|...######...|..###..###..|..##....##..|............|............")
    static let key = lines("............|...####.....|..##..##....|..#....#....|..##..##....|...####.....|.....##.....|.....##.....|.....####...|.....##.....|.....####...|............")
    static let moon = lines("....####....|..####......|.####.......|.###........|####........|####........|####........|####......#.|.####....##.|..########..|....####....|............")

    /// Signs of the systems, by the names in `Platforms`.
    static let systems: [String: [String]] = [
        "macOS": lines("......##....|.....##.....|..###..###..|.##########.|############|############|############|############|.##########.|.##########.|..########..|...##..##..."),
        "Windows": lines("#####..#####|#####..#####|#####..#####|#####..#####|#####..#####|............|............|#####..#####|#####..#####|#####..#####|#####..#####|#####..#####"),
        "Linux": lines("....####....|...######...|...#.##.#...|...######...|..###..###..|.###....###.|###......###|#.#......#.#|..#......#..|..##....##..|...######...|..###..###.."),
    ]

    private static func lines(_ text: String) -> [String] { text.split(separator: "|").map(String.init) }
}

/// Digits of a dot-matrix display, 5 by 7.
enum DotFont {
    private static let signs: [Character: [String]] = [
        "0": [".###.", "#...#", "#...#", "#...#", "#...#", "#...#", ".###."],
        "1": ["..#..", ".##..", "..#..", "..#..", "..#..", "..#..", ".###."],
        "2": [".###.", "#...#", "....#", "...#.", "..#..", ".#...", "#####"],
        "3": [".###.", "#...#", "....#", "..##.", "....#", "#...#", ".###."],
        "4": ["...#.", "..##.", ".#.#.", "#..#.", "#####", "...#.", "...#."],
        "5": ["#####", "#....", "####.", "....#", "....#", "#...#", ".###."],
        "6": [".###.", "#....", "#....", "####.", "#...#", "#...#", ".###."],
        "7": ["#####", "....#", "...#.", "..#..", "..#..", ".#...", ".#..."],
        "8": [".###.", "#...#", "#...#", ".###.", "#...#", "#...#", ".###."],
        "9": [".###.", "#...#", "#...#", ".####", "....#", "....#", ".###."],
        ":": [".", ".", "#", ".", "#", ".", "."],
        "/": ["....#", "....#", "...#.", "..#..", ".#...", "#....", "#...."],
    ]

    struct Dot: Hashable { let x: Int, y: Int, sign: Int }

    /// The dots of a text and its width in dots; one empty column between signs.
    static func dots(_ text: String) -> (dots: [Dot], width: Int) {
        var dots: [Dot] = [], x = 0
        for (index, sign) in text.enumerated() {
            guard let rows = signs[sign] else { continue }
            for (y, row) in rows.enumerated() {
                for (offset, mark) in row.enumerated() where mark == "#" { dots.append(Dot(x: x + offset, y: y, sign: index)) }
            }
            x += rows[0].count + 1
        }
        return (dots, max(x - 1, 0))
    }
}
