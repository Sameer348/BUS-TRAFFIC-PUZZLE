import XCTest
@testable import BusRush

final class GameRulesTests: XCTestCase {
    // Red minibus (4 seats) at top-left facing up; blue minibus below it facing up (blocked by red).
    private func stackedLevel(queue: [Int] = [0, 0, 0, 0, 1, 1, 1, 1], bays: Int = 3, moves: Int = 20) -> Level {
        makeLevel(buses: [bus(0, color: 0, x: 0, y: 0, .up), bus(1, color: 1, x: 0, y: 2, .up)],
                  queue: queue, bays: bays, moveLimit: moves)
    }

    func testBusGeometry() {
        let b = bus(0, color: 0, x: 1, y: 2, length: 3, capacity: 6, .right)
        XCTAssertEqual(b.cells, [GridPoint(1, 2), GridPoint(2, 2), GridPoint(3, 2)])
        XCTAssertEqual(b.frontCell, GridPoint(3, 2))
        XCTAssertEqual(b.exitRay(cols: 5, rows: 5), [GridPoint(4, 2)])
        let d = bus(1, color: 0, x: 0, y: 0, .down)
        XCTAssertEqual(d.frontCell, GridPoint(0, 1))
        XCTAssertEqual(d.exitRay(cols: 5, rows: 4), [GridPoint(0, 2), GridPoint(0, 3)])
    }

    func testMatchingPassengersBoardAndBusDeparts() {
        var s = GameState(level: stackedLevel())
        let out = s.tap(busID: 0)
        XCTAssertTrue(out.exited)
        let boards = out.events.filter { if case .board = $0 { return true } else { return false } }
        XCTAssertEqual(boards.count, 4)
        XCTAssertEqual(out.events.last, .depart(slot: 0, busID: 0))
        XCTAssertEqual(s.queueIndex, 4)
        XCTAssertEqual(s.freeBayCount, 3)
        XCTAssertEqual(s.departedCount, 1)
        XCTAssertEqual(s.status, .playing)
    }

    func testNonMatchingBusWaitsInBay() {
        // Blue must wait: the line starts with red riders.
        let level = makeLevel(buses: [bus(0, color: 0, x: 0, y: 2, .up), bus(1, color: 1, x: 2, y: 0, .up)],
                              queue: [0, 0, 0, 0, 1, 1, 1, 1])
        var s = GameState(level: level)
        let out = s.tap(busID: 1)
        XCTAssertTrue(out.exited)
        XCTAssertTrue(out.events.isEmpty)
        XCTAssertEqual(s.bays[0]?.busID, 1)
        XCTAssertEqual(s.bays[0]?.filled, 0)
        // Red arrives: red riders board, then the blue ones board the waiting blue bus. Both leave.
        let out2 = s.tap(busID: 0)
        XCTAssertEqual(out2.events.filter { if case .depart = $0 { return true } else { return false } }.count, 2)
        XCTAssertEqual(s.status, .won)
    }

    func testEarlierArrivalFillsFirst() {
        let level = makeLevel(buses: [bus(0, color: 2, x: 0, y: 0, .up), bus(1, color: 2, x: 2, y: 0, .up), bus(2, color: 1, x: 4, y: 0, .up)],
                              queue: [1, 2, 2, 2, 2, 2, 2, 2, 2, 1, 1, 1], bays: 4)
        var s = GameState(level: level)
        s.tap(busID: 0)
        s.tap(busID: 1)
        XCTAssertEqual(s.bays[0]?.filled, 0)
        let out = s.tap(busID: 2)
        // First blue rider boards bus 2, then all green riders fill bus 0 first, then bus 1.
        guard case let .board(slot, busID, _, _) = out.events[1] else { return XCTFail() }
        XCTAssertEqual(slot, 0)
        XCTAssertEqual(busID, 0)
        XCTAssertEqual(s.status, .won)
    }

    func testBlockedByBusCostsAMoveAndBump() {
        var s = GameState(level: stackedLevel())
        let out = s.tap(busID: 1)
        XCTAssertEqual(out.blocker, .bus(0))
        if case let .blocked(_, free, _) = out { XCTAssertEqual(free, 0) }
        XCTAssertEqual(s.movesUsed, 1)
        XCTAssertEqual(s.bumps, 1)
        XCTAssertEqual(s.lot.count, 2)
    }

    func testBlockedByObstacle() {
        let level = makeLevel(buses: [bus(0, color: 0, x: 0, y: 0, .right)], obstacles: [GridPoint(3, 0)], queue: [0, 0, 0, 0])
        var s = GameState(level: level)
        let out = s.tap(busID: 0)
        XCTAssertEqual(out.blocker, .obstacle(GridPoint(3, 0)))
        if case let .blocked(_, free, _) = out { XCTAssertEqual(free, 1) }
        XCTAssertTrue(s.removeObstacle(at: GridPoint(3, 0)))
        XCTAssertTrue(s.tap(busID: 0).exited)
        XCTAssertEqual(s.status, .won)
    }

    func testCollisionDetectionAcrossLanes() {
        // A horizontal bus crossing the vertical bus's path blocks it; a bus in another lane doesn't.
        let level = makeLevel(buses: [bus(0, color: 0, x: 2, y: 3, .up), bus(1, color: 1, x: 1, y: 1, .right), bus(2, color: 2, x: 4, y: 3, .up)],
                              queue: [1, 1, 1, 1, 0, 0, 0, 0, 2, 2, 2, 2])
        let s = GameState(level: level)
        XCTAssertFalse(s.canExit(0))
        XCTAssertTrue(s.canExit(1))
        XCTAssertTrue(s.canExit(2))
        XCTAssertEqual(Set(s.exitableBusIDs), [1, 2])
    }

    func testStationJamLoses() {
        let level = makeLevel(buses: [bus(0, color: 1, x: 0, y: 0, .up), bus(1, color: 2, x: 2, y: 0, .up), bus(2, color: 0, x: 4, y: 0, .up)],
                              queue: [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2], bays: 2)
        var s = GameState(level: level)
        s.tap(busID: 0)
        XCTAssertEqual(s.status, .playing)
        s.tap(busID: 1)
        XCTAssertEqual(s.status, .lost(.baysFull))
        XCTAssertEqual(s.tap(busID: 2), .ignored)
    }

    func testExtraBayRescuesJam() {
        let level = makeLevel(buses: [bus(0, color: 1, x: 0, y: 0, .up), bus(1, color: 2, x: 2, y: 0, .up), bus(2, color: 0, x: 4, y: 0, .up)],
                              queue: [0, 0, 0, 0, 1, 1, 1, 1, 2, 2, 2, 2], bays: 2)
        var s = GameState(level: level)
        s.tap(busID: 0)
        s.tap(busID: 1)
        XCTAssertTrue(s.addBaySlot())
        XCTAssertEqual(s.status, .playing)
        s.tap(busID: 2)
        XCTAssertEqual(s.status, .won)
    }

    func testOutOfMovesLoses() {
        var s = GameState(level: stackedLevel(moves: 2))
        s.tap(busID: 1) // bump
        s.tap(busID: 1) // bump
        XCTAssertEqual(s.status, .lost(.outOfMoves))
        s.addMoves(5)
        XCTAssertEqual(s.status, .playing)
        XCTAssertEqual(s.movesLeft, 5)
    }

    func testWinCondition() {
        var s = GameState(level: stackedLevel())
        s.tap(busID: 0)
        s.tap(busID: 1)
        XCTAssertEqual(s.status, .won)
        XCTAssertEqual(s.remainingPassengers, 0)
        XCTAssertTrue(s.lot.isEmpty)
        XCTAssertEqual(s.boardedPassengers, 8)
    }

    func testUndoBySnapshotRestoresEverything() {
        var s = GameState(level: stackedLevel())
        let snapshot = s
        s.tap(busID: 0)
        XCTAssertNotEqual(s.queueIndex, snapshot.queueIndex)
        s = snapshot
        XCTAssertEqual(s.queueIndex, 0)
        XCTAssertEqual(s.lot.count, 2)
        XCTAssertEqual(s.movesUsed, 0)
    }

    func testRestartGivesInitialState() {
        let level = stackedLevel()
        var s = GameState(level: level)
        s.tap(busID: 1)
        s.tap(busID: 0)
        let fresh = GameState(level: level)
        XCTAssertEqual(fresh.lot, level.buses)
        XCTAssertEqual(fresh.movesUsed, 0)
        XCTAssertEqual(fresh.bumps, 0)
        XCTAssertEqual(fresh.status, .playing)
    }
}

extension GameState: Equatable {
    public static func == (a: GameState, b: GameState) -> Bool {
        a.level == b.level && a.lot == b.lot && a.bays == b.bays && a.queue == b.queue && a.queueIndex == b.queueIndex
            && a.movesUsed == b.movesUsed && a.moveLimit == b.moveLimit && a.status == b.status && a.obstacles == b.obstacles
    }
}
