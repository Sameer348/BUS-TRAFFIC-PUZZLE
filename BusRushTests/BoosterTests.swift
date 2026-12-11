import XCTest
@testable import BusRush

final class BoosterTests: XCTestCase {
    func testCallRidersBringsMatchingRidersForward() {
        // Green bus waits; line is red×4 then green×4. Calling riders boards the greens straight away.
        let level = makeLevel(buses: [bus(0, color: 2, x: 0, y: 0, .up), bus(1, color: 0, x: 2, y: 2, .down)],
                              queue: [0, 0, 0, 0, 2, 2, 2, 2])
        var s = GameState(level: level)
        s.tap(busID: 0)
        XCTAssertEqual(s.bays[0]?.filled, 0)
        let before = s.queue.sorted()
        let events = s.callMatchingRiders()
        XCTAssertNotNil(events)
        XCTAssertEqual(s.queue.sorted(), before, "riders are reordered, never added or removed")
        XCTAssertEqual(s.freeBayCount, 3)
        XCTAssertEqual(s.departedCount, 1)
    }

    func testCallRidersDoesNothingWithoutAWaitingMatch() {
        var s = GameState(level: makeLevel(buses: [bus(0, color: 0, x: 0, y: 0, .up)], queue: [0, 0, 0, 0]))
        XCTAssertNil(s.callMatchingRiders())
    }

    func testRepaintKeepsColourTotalsAndHelpsTheLine() {
        // Two minibuses; only bus 1 can leave. The line wants red first, and red is the buried bus.
        let level = makeLevel(buses: [bus(0, color: 0, x: 0, y: 2, .up), bus(1, color: 1, x: 0, y: 0, .up)],
                              queue: [0, 0, 0, 0, 1, 1, 1, 1])
        var s = GameState(level: level)
        let totals = s.lot.reduce(into: [Int: Int]()) { $0[$1.color, default: 0] += $1.capacity }
        XCTAssertTrue(s.repaintBuses())
        XCTAssertEqual(s.lot.reduce(into: [Int: Int]()) { $0[$1.color, default: 0] += $1.capacity }, totals)
        XCTAssertEqual(s.bus(1)?.color, 0, "the free bus now has the colour the line needs")
        s.tap(busID: 1)
        s.tap(busID: 0)
        XCTAssertEqual(s.status, .won)
    }

    func testRepaintNeverMixesBusSizes() {
        let level = makeLevel(buses: [bus(0, color: 0, x: 0, y: 2, .up), bus(1, color: 1, x: 0, y: 0, length: 3, capacity: 6, .right)],
                              queue: [0, 0, 0, 0] + Array(repeating: 1, count: 6))
        var s = GameState(level: level)
        XCTAssertFalse(s.repaintBuses(), "a 4-seat and a 6-seat bus can't swap colours")
    }

    func testExtraBayLimit() {
        var s = GameState(level: makeLevel(buses: [bus(0, color: 0, x: 0, y: 0, .up)], queue: [0, 0, 0, 0], bays: 6))
        XCTAssertTrue(s.addBaySlot())
        XCTAssertEqual(s.bays.count, 7)
        XCTAssertFalse(s.addBaySlot())
    }

    func testExtraMoves() {
        var s = GameState(level: makeLevel(buses: [bus(0, color: 0, x: 0, y: 0, .up)], queue: [0, 0, 0, 0], moveLimit: 3))
        s.addMoves(5)
        XCTAssertEqual(s.moveLimit, 8)
    }

    func testRemoveObstacleOnlyRemovesExistingCone() {
        var s = GameState(level: makeLevel(buses: [bus(0, color: 0, x: 0, y: 0, .up)], obstacles: [GridPoint(2, 2)], queue: [0, 0, 0, 0]))
        XCTAssertFalse(s.removeObstacle(at: GridPoint(1, 1)))
        XCTAssertTrue(s.removeObstacle(at: GridPoint(2, 2)))
        XCTAssertTrue(s.obstacles.isEmpty)
    }

    @MainActor
    func testViewModelBoostersSpendInventoryOnlyWhenUseful() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("vm-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ProgressStore(fileURL: url)
        let vm = GameViewModel(level: 1, store: store)
        let undoBefore = store.progress.boosterCount(.undo)
        XCTAssertFalse(vm.use(.undo), "nothing to undo yet")
        XCTAssertEqual(store.progress.boosterCount(.undo), undoBefore)

        // Play the level's own first move, then undo it.
        let first = try XCTUnwrap(vm.level.plannedSolution.first)
        XCTAssertNotNil(vm.tapBus(first))
        vm.animationsFinished()
        XCTAssertTrue(vm.use(.undo))
        XCTAssertEqual(store.progress.boosterCount(.undo), undoBefore - 1)
        XCTAssertEqual(vm.state.movesUsed, 0)

        let moves = vm.state.moveLimit
        XCTAssertTrue(vm.use(.extraMoves))
        XCTAssertEqual(vm.state.moveLimit, moves + 5)
    }
}
