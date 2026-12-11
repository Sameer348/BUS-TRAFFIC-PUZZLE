import XCTest
@testable import BusRush

/// Builds small handmade levels for rule tests.
func makeLevel(cols: Int = 5, rows: Int = 5, buses: [BusSpec], obstacles: [GridPoint] = [],
               queue: [Int], bays: Int = 3, moveLimit: Int = 20) -> Level {
    Level(number: 9999, tier: .tutorial, cols: cols, rows: rows, buses: buses, obstacles: obstacles,
          queue: queue, baySlots: bays, moveLimit: moveLimit, plannedSolution: [])
}

func bus(_ id: Int, color: Int, x: Int, y: Int, length: Int = 2, capacity: Int = 4, _ dir: Direction) -> BusSpec {
    BusSpec(id: id, color: color, x: x, y: y, length: length, capacity: capacity, direction: dir)
}

extension MoveOutcome {
    var exited: Bool { if case .exited = self { return true } else { return false } }
    var events: [SettleEvent] { if case let .exited(_, _, e) = self { return e } else { return [] } }
    var blocker: Blocker? { if case let .blocked(_, _, b) = self { return b } else { return nil } }
}
