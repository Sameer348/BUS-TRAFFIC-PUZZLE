import XCTest
@testable import BusRush

/// Checks the complete 500-level campaign (and some endless levels).
final class LevelSystemTests: XCTestCase {
    nonisolated(unsafe) static var levels: [Level] = []

    override class func setUp() {
        super.setUp()
        if levels.isEmpty { levels = (1...500).map(LevelGenerator.generate) }
    }

    func testThereAreFiveHundredLevels() {
        XCTAssertEqual(Self.levels.count, 500)
        XCTAssertEqual(Self.levels.map(\.number), Array(1...500))
    }

    func testEveryLevelIsUnique() {
        XCTAssertEqual(Set(Self.levels.map(\.signature)).count, 500)
    }

    func testGenerationIsDeterministic() {
        for n in [1, 37, 150, 275, 499] {
            XCTAssertEqual(LevelGenerator.generate(n), Self.levels[n - 1], "level \(n)")
        }
    }

    func testEveryLevelIsWellFormed() {
        for l in Self.levels {
            // Riders per colour exactly fill that colour's seats.
            let seats = l.buses.reduce(into: [Int: Int]()) { $0[$1.color, default: 0] += $1.capacity }
            let riders = l.queue.reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }
            XCTAssertEqual(seats, riders, "level \(l.number)")
            // No overlaps, everything inside the lot.
            var cells = Set<GridPoint>(l.obstacles)
            for b in l.buses {
                XCTAssertTrue([2, 3].contains(b.length))
                XCTAssertEqual(b.capacity, b.length == 2 ? 4 : (b.isDoubleDecker ? 8 : 6))
                for c in b.cells {
                    XCTAssertTrue(c.x >= 0 && c.x < l.cols && c.y >= 0 && c.y < l.rows, "level \(l.number) bus \(b.id)")
                    XCTAssertFalse(cells.contains(c), "level \(l.number) overlap at \(c)")
                    cells.insert(c)
                }
            }
            XCTAssertGreaterThanOrEqual(l.moveLimit, l.buses.count)
            XCTAssertEqual(Set(l.buses.map(\.id)).count, l.buses.count)
        }
    }

    func testPlannedSolutionWinsEveryLevel() {
        for l in Self.levels {
            XCTAssertTrue(LevelGenerator.verify(l), "level \(l.number)")
        }
    }

    func testSolverIndependentlySolvesAllFiveHundred() {
        var worst = 0
        for l in Self.levels {
            guard let r = Solver.solve(level: l, nodeLimit: 2_000_000) else {
                XCTFail("solver found no solution for level \(l.number)")
                continue
            }
            worst = max(worst, r.nodesExplored)
            // Replay the solver's answer through the real rules.
            var s = GameState(level: l)
            for id in r.moves { XCTAssertTrue(s.tap(busID: id).exited, "level \(l.number)") }
            XCTAssertEqual(s.status, .won, "level \(l.number)")
        }
        print("Solver: hardest level needed \(worst) nodes")
    }

    func testDifficultyRises() {
        func avgBuses(_ t: Tier) -> Double {
            let ls = Self.levels.filter { $0.tier == t }
            return Double(ls.map(\.buses.count).reduce(0, +)) / Double(ls.count)
        }
        let order = Tier.allCases.map(avgBuses)
        for i in 1..<order.count { XCTAssertGreaterThan(order[i], order[i - 1]) }
        XCTAssertEqual(Self.levels.filter { $0.tier == .tutorial }.count, 20)
        XCTAssertEqual(Self.levels.filter { $0.tier == .easy }.count, 80)
        XCTAssertEqual(Self.levels.filter { $0.tier == .medium }.count, 100)
        XCTAssertEqual(Self.levels.filter { $0.tier == .hard }.count, 150)
        XCTAssertEqual(Self.levels.filter { $0.tier == .expert }.count, 150)
        XCTAssertGreaterThan(Self.levels[499].obstacles.count, Self.levels[0].obstacles.count)
    }

    func testEndlessLevelsAreGeneratedAndSolvable() {
        for n in [501, 640, 1000, 5000] {
            let l = LevelGenerator.generate(n)
            XCTAssertTrue(LevelGenerator.verify(l), "endless \(n)")
            XCTAssertNotNil(Solver.solve(level: l, nodeLimit: 2_000_000), "endless \(n)")
        }
    }

    func testSolverReportsUnsolvablePosition() {
        // One bay, two waiting colours: whatever you tap first jams the station.
        let l = makeLevel(buses: [bus(0, color: 1, x: 0, y: 0, .up), bus(1, color: 2, x: 2, y: 0, .up)],
                          queue: [2, 2, 2, 2, 1, 1, 1, 1], bays: 1)
        var s = GameState(level: l)
        XCTAssertNotNil(Solver.solve(s), "tapping bus 1 first works")
        s.tap(busID: 0)
        XCTAssertEqual(s.status, .lost(.baysFull))
        XCTAssertNil(Solver.solve(s))
    }

    func testHintMatchesAWinningMove() throws {
        let l = Self.levels[24]
        var s = GameState(level: l)
        while s.status == .playing {
            let id = try XCTUnwrap(Solver.hint(for: s, nodeLimit: 2_000_000))
            XCTAssertTrue(s.tap(busID: id).exited)
        }
        XCTAssertEqual(s.status, .won)
    }

    @MainActor
    func testCatalogCachesLevels() {
        let a = LevelCatalog.shared.level(42)
        let b = LevelCatalog.shared.level(42)
        XCTAssertEqual(a, b)
        XCTAssertEqual(LevelCatalog.campaignCount, 500)
    }
}
