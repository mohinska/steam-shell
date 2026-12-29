import Foundation

/// Small moving pictures for the moments of waiting, drawn dot by dot. A frame depends only on the time,
/// so the scenes can be tested and never drift. A value above 1 is a light: a window, a lamp.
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
        return DotImage(cols: Self.cols, rows: Self.rows, values: dots.values, photo: false)
    }

    private struct Dots {
        var values = [Double](repeating: 0.02, count: DotScene.cols * DotScene.rows)

        mutating func set(_ x: Int, _ y: Int, _ value: Double, over: Bool = false) {
            guard (0..<DotScene.cols).contains(x), (0..<DotScene.rows).contains(y) else { return }
            let at = y * DotScene.cols + x
            values[at] = over ? value : max(values[at], value)
        }

        /// "#" is a dot, "o" a light, "-" an empty place that hides what is behind
        mutating func draw(_ sprite: [String], x: Int, y: Int, _ value: Double) {
            for (row, line) in sprite.enumerated() {
                for (column, sign) in line.enumerated() {
                    switch sign {
                    case "#": set(x + column, y + row, value, over: true)
                    case "o": set(x + column, y + row, DotScene.light, over: true)
                    case "-": set(x + column, y + row, 0.02, over: true)
                    default: break
                    }
                }
            }
        }
    }

    /// The same number for the same place, between 0 and 1.
    private static func random(_ n: Int) -> Double {
        let value = abs(sin(Double(n) * 127.1 + 11.7) * 43758.5453)
        return value - value.rounded(.down)
    }

    private static func sky(_ dots: inout Dots, _ time: Double, to bottom: Int, moon: Bool = true) {
        for n in 0..<26 {
            let x = Int(random(n) * Double(cols)), y = Int(random(n + 100) * Double(bottom))
            dots.set(x, y, 0.35 + 0.3 * sin(time * (0.6 + random(n + 200)) + Double(n)))
        }
        if moon { dots.draw([".##.", "####", "####", ".##."], x: 80, y: 3, 0.9) }
    }

    // MARK: the cat

    private static let cat = [
        "...............#..#.",
        "##.............####.",
        ".##...........##-##.",
        "..##.########.#####.",
        "...###############..",
        "....#############...",
        "....############....",
    ]
    private static let legs = [
        ["...###......####....", "..##...........##...", ".##.............##.."],
        ["....##.......###....", "....##......##......", "...##......##......."],
        [".....###..###.......", "......##.##.........", ".....##...##........"],
        ["....####....##......", "...##..##...##......", "..##....#....##....."],
    ]
    private static let trees = [
        ["...#...", "..###..", ".#####.", "..###..", ".#####.", "#######", "...#..."],
        [".####.", "######", "######", ".####.", "..##..", "..##.."],
        ["...#...", "..###..", ".#####.", "#######", "##o#o##", "#######"],
        ["..#..", ".###.", "#####"],
    ]

    private static func run(_ dots: inout Dots, _ time: Double) {
        let ground = rows - 3
        sky(&dots, time, to: 16)
        for x in 0..<cols {
            let far = Double(x) + time * 2.5, near = Double(x) + time * 6
            let farTop = 17 + 3.5 * sin(far / 9) + 2 * sin(far / 4.1)
            let nearTop = 22 + 2 * sin(near / 11) + 1.2 * sin(near / 5.3)
            dots.set(x, Int(farTop), 0.42)
            for y in Int(nearTop)..<ground {
                let edge = y == Int(nearTop)
                if edge || (x + Int(time * 6) + y).isMultiple(of: 2) { dots.set(x, y, edge ? 0.45 : 0.12, over: true) }
            }
            if (x + Int(time * 16)).isMultiple(of: 3) { dots.set(x, ground + 1, 0.4) }
        }
        let step = Int(time * 16), space = 21
        for n in (step / space)...((step + cols) / space + 1) {
            let sprite = trees[Int(random(n) * Double(trees.count))]
            let x = n * space + Int(random(n + 50) * 9) - step
            dots.draw(sprite, x: x, y: ground - sprite.count, 0.6)
        }
        let pose = Int(time * 11) % legs.count
        let top = ground - 9 - (pose == 2 ? 1 : 0)
        dots.draw(cat, x: 30, y: top, 1)
        dots.draw(legs[pose], x: 30, y: top + cat.count, 1)
    }

    // MARK: the submarine

    private static let submarine = [
        "...........###........",
        "...........#..........",
        ".........######.......",
        ".........######.......",
        "#..################...",
        "#.######--##--##--###.",
        "########--##--##--###o",
        "#.###################.",
        "#..################...",
    ]
    private static let fish = ["#..##.", "######", "#..##."]

    private static func dive(_ dots: inout Dots, _ time: Double) {
        for x in 0..<cols {
            let surface = 1.6 + 0.9 * sin(Double(x) / 5 + time * 1.6)
            dots.set(x, Int(surface.rounded()), 0.45)
            let world = Double(x) + time * 7
            let bed = 26.5 + 1.4 * sin(world / 8) + 0.8 * sin(world / 3.7)
            for y in Int(bed)..<rows { dots.set(x, y, y == Int(bed) ? 0.5 : 0.22) }
        }
        let step = Int(time * 7)
        for n in (step / 13)...((step + cols) / 13 + 1) { // weeds sway
            let tall = 3 + Int(random(n) * 5), x = n * 13 + Int(random(n + 9) * 8) - step
            for part in 0..<tall { dots.set(x + Int((sin(time * 1.8 + Double(part) * 0.7 + Double(n)) * 0.9).rounded()), 26 - part, 0.45) }
        }
        let y = 11 + Int((1.6 * sin(time * 1.3)).rounded()), x = 26
        for far in 1..<34 { // the light ahead
            let spread = Int(Double(far) * 0.2)
            for side in -spread...spread where (far + side).isMultiple(of: 2) { dots.set(x + 21 + far, y + 6 + side, 0.34 - Double(far) * 0.007) }
        }
        for n in 0..<2 {
            let span = Double(cols + 30), at = (time * (9 + Double(n) * 5) + Double(n) * 60).truncatingRemainder(dividingBy: span)
            dots.draw(fish, x: cols - Int(at), y: 7 + n * 13, 0.55)
        }
        for n in 0..<7 {
            let age = (time * 0.7 + Double(n) / 7).truncatingRemainder(dividingBy: 1)
            dots.set(x - 1 - Int(age * 9) - n % 2, y + 5 - Int(age * 12) + n % 3, 0.8 * (1 - age))
        }
        dots.draw(submarine, x: x, y: y, 1)
        // the propeller
        if Int(time * 10).isMultiple(of: 2) { for row in [4, 8] { dots.set(x, y + row, 0.1, over: true) } }
    }

    // MARK: the lighthouse

    private static let tower = [
        "...##...", "..####..", "..#oo#..", "..#oo#..", ".######.", "..####..", "..----..", "..####..", "..####..", "..----..",
        ".######.", ".######.", ".------.", ".######.", "########", "########",
    ]

    private static func beam(_ dots: inout Dots, _ time: Double) {
        sky(&dots, time, to: 18, moon: false)
        let x = 44, y = 8, lamp = y + 2
        let turn = cos(time * 1.5) // towards the right, at us, towards the left
        let long = Int(abs(turn) * 52)
        if long > 3 {
            for far in 4..<long {
                let spread = Int(1 + Double(far) * 0.13)
                for side in -spread...spread {
                    let strength = 0.62 - Double(far) / 52 * 0.42
                    if (far + side).isMultiple(of: 2) { dots.set(x + (turn > 0 ? 3 + far : 4 - far), lamp + side, strength) }
                }
            }
        }
        for column in 0..<cols {
            for row in 0..<3 {
                let wave = sin(Double(column) / (3.5 + Double(row)) + time * (1.4 - Double(row) * 0.35) + Double(row) * 2)
                if wave > 0.1 { dots.set(column, 25 + row * 2 - (wave > 0.8 ? 1 : 0), 0.5 - Double(row) * 0.1) }
            }
        }
        dots.draw(["....##########....", "..##############..", "##################"], x: x - 5, y: y + tower.count, 0.5)
        dots.draw(tower, x: x, y: y, 1)
    }

    // MARK: the moth

    private static let lantern = [
        "...#...", ".#####.", "#######", ".#ooo#.", ".#ooo#.", ".#ooo#.", "..###..",
        "...#...", "...#...", "...#...", "...#...", "...#...", "..###..", ".#####.",
    ]
    private static let wings = [
        ["##...##", "###.###", ".#####.", "..###..", ".##.##."],
        ["...#...", ".##.##.", "#######", "##.#.##", "..#.#.."],
        [".......", "..###..", ".#####.", "###.###", "##...##"],
        ["...#...", ".##.##.", "#######", "##.#.##", "..#.#.."],
    ]

    private static func moth(_ dots: inout Dots, _ time: Double) {
        sky(&dots, time, to: 24)
        let x = 45, y = 13
        for row in -9...9 { // the glow breathes
            for column in -16...16 {
                let far = sqrt(Double(row * row) * 2.2 + Double(column * column))
                let reach = 12.5 + 1.2 * sin(time * 2)
                if far < reach, (row + column).isMultiple(of: 2) { dots.set(x + 3 + column, y + 4 + row, 0.44 * (1 - far / reach) + 0.12) }
            }
        }
        for column in 0..<cols where column.isMultiple(of: 3) { dots.set(column, rows - 2, 0.4) }
        dots.draw(lantern, x: x, y: y, 0.95)
        let angle = time * 1.7
        let mothX = Double(x) + 21 * cos(angle) + 3 * sin(time * 5.3), mothY = Double(y) - 3 + 6.5 * sin(angle * 2) + 1.2 * sin(time * 7.1)
        dots.draw(wings[Int(time * 14) % wings.count], x: Int(mothX), y: Int(mothY), 1)
    }
}
