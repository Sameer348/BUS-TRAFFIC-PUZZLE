import Foundation

/// A cell coordinate in the parking lot. `y == 0` is the top row.
struct GridPoint: Hashable, Codable, Sendable {
    var x: Int
    var y: Int

    init(_ x: Int, _ y: Int) {
        self.x = x
        self.y = y
    }
}

/// The way a bus faces. A bus can only drive forward, in this direction.
enum Direction: Int, Codable, CaseIterable, Sendable {
    case up = 0, down, left, right

    var dx: Int {
        switch self {
        case .left: return -1
        case .right: return 1
        default: return 0
        }
    }

    var dy: Int {
        switch self {
        case .up: return -1
        case .down: return 1
        default: return 0
        }
    }

    var isHorizontal: Bool { self == .left || self == .right }

    var opposite: Direction {
        switch self {
        case .up: return .down
        case .down: return .up
        case .left: return .right
        case .right: return .left
        }
    }
}

/// A bus as placed in the parking lot.
struct BusSpec: Codable, Hashable, Sendable, Identifiable {
    var id: Int
    /// Index into the 8-colour palette (see `GameColor`).
    var color: Int
    /// Top-left cell of the bus.
    var x: Int
    var y: Int
    /// Cells the bus covers: 2 (minibus) or 3 (city bus / double-decker).
    var length: Int
    /// Seats: 4 (minibus), 6 (city bus) or 8 (double-decker).
    var capacity: Int
    var direction: Direction

    var cells: [GridPoint] {
        (0..<length).map { i in
            direction.isHorizontal ? GridPoint(x + i, y) : GridPoint(x, y + i)
        }
    }

    var frontCell: GridPoint {
        switch direction {
        case .left, .up: return GridPoint(x, y)
        case .right: return GridPoint(x + length - 1, y)
        case .down: return GridPoint(x, y + length - 1)
        }
    }

    /// Cells between the bus's nose and the edge of the lot, nearest first.
    func exitRay(cols: Int, rows: Int) -> [GridPoint] {
        var out: [GridPoint] = []
        var p = frontCell
        while true {
            p = GridPoint(p.x + direction.dx, p.y + direction.dy)
            guard p.x >= 0, p.x < cols, p.y >= 0, p.y < rows else { break }
            out.append(p)
        }
        return out
    }

    var isDoubleDecker: Bool { capacity >= 8 }

    static func capacity(length: Int, doubleDecker: Bool) -> Int {
        if length <= 2 { return 4 }
        return doubleDecker ? 8 : 6
    }
}

/// Difficulty bands of the 500 handmade-by-generator levels.
enum Tier: Int, Codable, CaseIterable, Sendable {
    case tutorial, easy, medium, hard, expert

    static func of(level n: Int) -> Tier {
        switch n {
        case ...20: return .tutorial
        case ...100: return .easy
        case ...200: return .medium
        case ...350: return .hard
        default: return .expert
        }
    }

    var title: String {
        switch self {
        case .tutorial: return "Tutorial"
        case .easy: return "Easy"
        case .medium: return "Medium"
        case .hard: return "Hard"
        case .expert: return "Expert"
        }
    }

    var range: ClosedRange<Int> {
        switch self {
        case .tutorial: return 1...20
        case .easy: return 21...100
        case .medium: return 101...200
        case .hard: return 201...350
        case .expert: return 351...500
        }
    }
}

/// A complete, self-contained puzzle.
struct Level: Codable, Hashable, Sendable {
    var number: Int
    var tier: Tier
    var cols: Int
    var rows: Int
    var buses: [BusSpec]
    var obstacles: [GridPoint]
    /// Passenger colours, front of the line first.
    var queue: [Int]
    var baySlots: Int
    var moveLimit: Int
    /// One known winning order of bus taps (bus ids). Proof the level is solvable.
    var plannedSolution: [Int]

    var colorsUsed: [Int] { Array(Set(buses.map(\.color))).sorted() }

    /// Stable text fingerprint used to check that every level is unique.
    var signature: String {
        var s = "\(cols)x\(rows)|b\(baySlots)|"
        for b in buses.sorted(by: { ($0.y, $0.x) < ($1.y, $1.x) }) {
            s += "\(b.x),\(b.y),\(b.length),\(b.capacity),\(b.direction.rawValue),\(b.color);"
        }
        s += "|o"
        for o in obstacles.sorted(by: { ($0.y, $0.x) < ($1.y, $1.x) }) { s += "\(o.x),\(o.y);" }
        s += "|q" + queue.map(String.init).joined()
        return s
    }
}
