import Foundation

/// Small moving pictures for the moments of waiting, drawn dot by dot. A frame depends only on the time,
/// so the scenes can be tested and never drift. Things move by parts of a dot: a dot grows while its neighbour shrinks,
/// which is what makes the movement smooth. A value above 1 is a light: a window, a lamp.
enum DotScene: CaseIterable {
    /// a cat runs through a night landscape
    case run
    /// a submarine looks for something in the deep
    case dive
    /// the beam of a lighthouse goes around
    case beam
    /// a moth and a street lamp
    case moth

    static let cols = 96, rows = 30
    private static let light = 2.0

    func frame(at time: Double) -> DotImage {
        var dots = Dots()
        switch self {
        case .run: Self.run(&dots, time)
        case .dive: Self.dive(&dots, time)
        case .beam: Self.beam(&dots, time)
        case .moth: Self.moth(&dots, time)
        }
        dots.shimmer(time)
        return DotImage(cols: Self.cols, rows: Self.rows, values: dots.values, photo: false)
    }

    private struct Dots {
        var values = [Double](repeating: 0.02, count: DotScene.cols * DotScene.rows)

        mutating func set(_ x: Int, _ y: Int, _ value: Double, over: Bool = false) {
            guard (0..<DotScene.cols).contains(x), (0..<DotScene.rows).contains(y) else { return }
            let at = y * DotScene.cols + x
            values[at] = over ? value : max(values[at], value)
        }

        /// A single dot between the cells: up to four of them share it.
        mutating func point(_ x: Double, _ y: Double, _ value: Double) {
            let left = x.rounded(.down), top = y.rounded(.down)
            for (row, down) in [(0, 1 - (y - top)), (1, y - top)] {
                for (column, across) in [(0, 1 - (x - left)), (1, x - left)] {
                    set(Int(left) + column, Int(top) + row, value * down * across)
                }
            }
        }

        /// A dot of an outline that may lie between two rows.
        mutating func edge(_ x: Int, _ y: Double, _ value: Double) {
            let top = y.rounded(.down)
            set(x, Int(top), value * (1 - (y - top)))
            set(x, Int(top) + 1, value * (y - top))
        }

        /// "#" is a dot, "o" a light, "-" an empty place that hides what is behind.
        /// With `next` the drawing is on its way from one pose to another, `part` of 1 is done.
        mutating func draw(_ sprite: [[UInt8]], next: [[UInt8]]? = nil, part: Double = 0, x: Double, y: Double, _ value: Double) {
            let left = Int(x.rounded(.down)), top = Int(y.rounded(.down))
            let moveX = x - Double(left), moveY = y - Double(top)
            let shares = [(0, 0, (1 - moveX) * (1 - moveY)), (1, 0, moveX * (1 - moveY)), (0, 1, (1 - moveX) * moveY), (1, 1, moveX * moveY)]
            var poses: [(pose: [[UInt8]], weight: Double)] = [(sprite, next == nil ? 1 : 1 - part)]
            if let next { poses.append((next, part)) }
            for row in 0...sprite.count {
                for column in 0...sprite[0].count {
                    let toX = left + column, toY = top + row
                    guard (0..<DotScene.cols).contains(toX), (0..<DotScene.rows).contains(toY) else { continue }
                    var solid = 0.0, empty = 0.0, light = 0.0
                    for (pose, weight) in poses {
                        for (dx, dy, share) in shares where share > 0 {
                            let fromX = column - dx, fromY = row - dy
                            guard fromY >= 0, fromY < pose.count, fromX >= 0, fromX < pose[fromY].count else { continue }
                            switch pose[fromY][fromX] {
                            case 1: solid += share * weight
                            case 2: light += share * weight
                            case 3: empty += share * weight
                            default: break
                            }
                        }
                    }
                    let at = toY * DotScene.cols + toX
                    if light > 0.5 {
                        values[at] = DotScene.light
                    } else if solid + empty + light > 0 {
                        values[at] = min(values[at], 1) * (1 - solid - empty - light) + value * (solid + light) + 0.02 * empty
                    }
                }
            }
        }

        /// Every dot breathes at its own pace, and here and there one flashes up.
        mutating func shimmer(_ time: Double) {
            for at in values.indices {
                let own = DotScene.noise[at], pace = DotScene.noise[(at * 7 + 13) % values.count]
                if values[at] > 1 { continue }
                values[at] *= 0.86 + 0.14 * sin(time * (2.5 + pace * 5) + own * 40)
                let turn = (time * (0.12 + own * 0.2) + pace * 9).truncatingRemainder(dividingBy: 1)
                if turn < 0.09, pace > 0.72 {
                    values[at] = min(values[at] + (values[at] > 0.3 ? 0.3 : 0.42) * sin(turn / 0.09 * .pi), 1)
                }
            }
        }
    }

    private static let noise = (0..<cols * rows).map { random($0) }

    private static func sprite(_ rows: [String]) -> [[UInt8]] {
        rows.map { $0.map { $0 == "#" ? 1 : $0 == "o" ? 2 : $0 == "-" ? 3 : 0 } }
    }

    /// Slow at both ends.
    private static func ease(_ part: Double) -> Double { part * part * (3 - 2 * part) }

    /// The same number for the same place, between 0 and 1.
    private static func random(_ n: Int) -> Double {
        let value = abs(sin(Double(n) * 127.1 + 11.7) * 43758.5453)
        return value - value.rounded(.down)
    }

    private static let moonSprite = sprite([".##.", "####", "####", ".##."])

    private static func sky(_ dots: inout Dots, _ time: Double, to bottom: Int, moon: Bool = true) {
        for n in 0..<26 {
            let x = Int(random(n) * Double(cols)), y = Int(random(n + 100) * Double(bottom))
            dots.set(x, y, 0.35 + 0.3 * sin(time * (0.6 + random(n + 200)) + Double(n)))
        }
        if moon { dots.draw(moonSprite, x: 80, y: 3, 0.9) }
    }

    // MARK: the cat

    private static let cat = sprite([
        "...............#..#.",
        "##.............####.",
        ".##...........##-##.",
        "..##.########.#####.",
        "...###############..",
        "....#############...",
        "....############....",
    ])
    private static let legs = [
        ["...###......####....", "..##...........##...", ".##.............##.."],
        ["....##.......###....", "....##......##......", "...##......##......."],
        [".....###..###.......", "......##.##.........", ".....##...##........"],
        ["....####....##......", "...##..##...##......", "..##....#....##....."],
    ].map(sprite)
    private static let trees = [
        ["...#...", "..###..", ".#####.", "..###..", ".#####.", "#######", "...#..."],
        [".####.", "######", "######", ".####.", "..##..", "..##.."],
        ["...#...", "..###..", ".#####.", "#######", "##o#o##", "#######"],
        ["..#..", ".###.", "#####"],
    ].map(sprite)

    private static func run(_ dots: inout Dots, _ time: Double) {
        let ground = rows - 3
        sky(&dots, time, to: 16)
        for x in 0..<cols {
            let far = Double(x) + time * 2, near = Double(x) + time * 5
            let farTop = 17 + 3.5 * sin(far / 9) + 2 * sin(far / 4.1)
            let nearTop = 22 + 2 * sin(near / 11) + 1.2 * sin(near / 5.3)
            dots.edge(x, farTop, 0.42)
            for y in Int(nearTop.rounded(.up))..<ground { dots.set(x, y, 0.13, over: true) }
            dots.edge(x, nearTop, 0.45)
            dots.set(x, ground + 1, 0.12 + 0.36 * max(cos((Double(x) + time * 13) * .pi / 2), 0))
        }
        let way = time * 13, space = 21
        for n in (Int(way) / space - 1)...((Int(way) + cols) / space + 1) {
            let tree = trees[Int(random(n) * Double(trees.count))]
            dots.draw(tree, x: Double(n * space) + (random(n + 50) * 9).rounded() - way, y: Double(ground - tree.count), 0.55)
        }
        let stride = time * 8.5, pose = Int(stride) % legs.count, part = ease(stride - stride.rounded(.down))
        let top = Double(ground - 10) - 0.22 * (1 + sin(stride * .pi / 2)) / 2
        dots.draw(legs[pose], next: legs[(pose + 1) % legs.count], part: part, x: 30, y: top + Double(cat.count), 1)
        dots.draw(cat, x: 30, y: top, 1)
    }

    // MARK: the submarine

    private static let submarine = sprite([
        "...........###........",
        "...........#..........",
        ".........######.......",
        ".........######.......",
        "#..################...",
        "#.######--##--##--###.",
        "########--##--##--###o",
        "#.###################.",
        "#..################...",
    ])
    private static let fish = sprite(["#..##.", "######", "#..##."])

    private static func dive(_ dots: inout Dots, _ time: Double) {
        let way = time * 5.5
        for x in 0..<cols {
            dots.edge(x, 1.6 + 0.9 * sin(Double(x) / 5 + time * 1.4), 0.5)
            let world = Double(x) + way
            let bed = 25.5 + 1.4 * sin(world / 8) + 0.8 * sin(world / 3.7)
            for y in Int(bed.rounded(.up))..<rows { dots.set(x, y, 0.2) }
            dots.edge(x, bed, 0.5)
        }
        for n in (Int(way) / 13 - 1)...((Int(way) + cols) / 13 + 1) { // weeds sway
            let tall = 3 + Int(random(n + 40) * 5), x = Double(n * 13) + random(n + 49) * 8 - way
            for part in 0..<tall { dots.point(x + sin(time * 1.6 + Double(part) * 0.6 + Double(n)) * 0.22 * Double(part), Double(25 - part), 0.5) }
        }
        let y = 11 + 1.6 * sin(time * 1.2), x = 26 + 0.8 * sin(time * 0.7)
        for far in 1..<36 { // the light ahead fades and flickers a little
            let wide = Double(far) * 0.2
            for side in -8...8 {
                let inside = min(max(wide + 1 - abs(Double(side)), 0), 1)
                dots.point(x + 21 + Double(far), y + 6 + Double(side), inside * (0.36 - Double(far) * 0.009) * (0.92 + 0.08 * sin(time * 9 + Double(far))))
            }
        }
        for n in 0..<2 {
            let span = Double(cols + 30), at = (time * (7 + Double(n) * 4) + Double(n) * 60).truncatingRemainder(dividingBy: span)
            dots.draw(fish, x: Double(cols) - at, y: Double(7 + n * 12) + 0.8 * sin(time * 2 + Double(n) * 3), 0.6)
        }
        for n in 0..<9 {
            let age = (time * 0.55 + Double(n) / 9).truncatingRemainder(dividingBy: 1)
            dots.point(x - 1 - age * 12 + sin(age * 9 + Double(n)), y + 5 - age * 12, 0.9 * (1 - age))
        }
        dots.draw(submarine, x: x, y: y, 1)
    }

    // MARK: the lighthouse

    private static let tower = sprite([
        "...##...", "..####..", "..#oo#..", "..#oo#..", ".######.", "..####..", "..----..", "..####..", "..####..", "..----..",
        ".######.", ".######.", ".------.", ".######.", "########", "########",
    ])

    private static let rock = sprite(["....##########....", "..##############..", "##################"])

    private static func beam(_ dots: inout Dots, _ time: Double) {
        sky(&dots, time, to: 18, moon: false)
        let x = 44, y = 8, lamp = y + 2
        let turn = cos(time * 1.2) // towards the right, at us, towards the left
        let long = abs(turn) * 56
        for far in 4..<56 {
            let end = min(max((long - Double(far)) / 9, 0), 1) // no hard end, the beam grows and melts
            guard end > 0 else { break }
            let wide = 1 + Double(far) * 0.13
            for side in -9...9 {
                let inside = min(max(wide + 1 - abs(Double(side)), 0), 1)
                dots.set(x + (turn > 0 ? 3 + far : 4 - far), lamp + side, end * inside * (0.62 - Double(far) / 56 * 0.46))
            }
        }
        for column in 0..<cols {
            for row in 0..<3 {
                let wave = sin(Double(column) / (3.5 + Double(row)) + time * (1.3 - Double(row) * 0.35) + Double(row) * 2)
                dots.edge(column, Double(25 + row * 2) - 0.8 * max(wave, 0), (0.5 - Double(row) * 0.1) * min(max(wave * 2 + 0.3, 0), 1))
            }
        }
        dots.draw(rock, x: Double(x - 5), y: Double(y + tower.count), 0.5)
        dots.draw(tower, x: Double(x), y: Double(y), 1)
    }

    // MARK: the moth

    private static let lantern = sprite([
        "...#...", ".#####.", "#######", ".#ooo#.", ".#ooo#.", ".#ooo#.", "..###..",
        "...#...", "...#...", "...#...", "...#...", "...#...", "..###..", ".#####.",
    ])
    private static let wings = [
        ["##...##", "###.###", ".#####.", "..###..", ".##.##."],
        ["...#...", ".##.##.", "#######", "##.#.##", "..#.#.."],
        [".......", "..###..", ".#####.", "###.###", "##...##"],
        ["...#...", ".##.##.", "#######", "##.#.##", "..#.#.."],
    ].map(sprite)

    private static func moth(_ dots: inout Dots, _ time: Double) {
        sky(&dots, time, to: 24)
        let x = 45, y = 13
        for row in -9...9 { // the glow breathes
            for column in -16...16 {
                let far = sqrt(Double(row * row) * 2.2 + Double(column * column))
                let reach = 12.5 + 1.2 * sin(time * 1.7)
                if far < reach { dots.set(x + 3 + column, y + 4 + row, 0.5 * (1 - far / reach) * (0.94 + 0.06 * sin(time * 11))) }
            }
        }
        for column in 0..<cols where column.isMultiple(of: 3) { dots.set(column, rows - 2, 0.4) }
        dots.draw(lantern, x: Double(x), y: Double(y), 0.95)
        let angle = time * 1.4
        let mothX = Double(x) + 21 * cos(angle) + 2.5 * sin(time * 3.7), mothY = Double(y) - 3 + 6.5 * sin(angle * 2) + sin(time * 5)
        let beat = time * 11, pose = Int(beat) % wings.count
        dots.draw(wings[pose], next: wings[(pose + 1) % wings.count], part: beat - beat.rounded(.down), x: mothX, y: mothY, 1)
    }
}
