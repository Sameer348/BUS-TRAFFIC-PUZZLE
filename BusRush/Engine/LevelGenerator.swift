import Foundation

/// SplitMix64: tiny, fast, and fully deterministic on every platform and Swift version
/// (unlike the standard library's random helpers, whose algorithms are not guaranteed).
struct SeededRandom: Sendable {
    private var state: UInt64

    init(seed: UInt64) { state = seed }

    mutating func next() -> UInt64 {
        state &+= 0x9E37_79B9_7F4A_7C15
        var z = state
        z = (z ^ (z >> 30)) &* 0xBF58_476D_1CE4_E5B9
        z = (z ^ (z >> 27)) &* 0x94D0_49BB_1331_11EB
        return z ^ (z >> 31)
    }

    /// Uniform integer in `0..<n`.
    mutating func int(_ n: Int) -> Int {
        precondition(n > 0)
        return Int(next() % UInt64(n))
    }

    mutating func int(in r: ClosedRange<Int>) -> Int { r.lowerBound + int(r.count) }

    /// Uniform double in `0..<1`.
    mutating func unit() -> Double { Double(next() >> 11) / Double(UInt64(1) << 53) }

    mutating func chance(_ p: Double) -> Bool { unit() < p }

    mutating func shuffle<T>(_ a: inout [T]) {
        guard a.count > 1 else { return }
        for i in stride(from: a.count - 1, to: 0, by: -1) {
            a.swapAt(i, int(i + 1))
        }
    }

    mutating func pick<T>(_ a: [T]) -> T { a[int(a.count)] }
}

struct LevelParams: Sendable, Equatable {
    var cols: Int
    var rows: Int
    var busCount: Int
    var colorCount: Int
    var longChance: Double
    var deckerChance: Double
    var obstacles: Int
    var bays: Int
    /// Chance that a bus already waiting at the station keeps waiting (makes the station tighter).
    var holdChance: Double
    /// How strongly the planned route prefers digging out buried buses.
    var depthBias: Double
    /// Extra moves on top of the minimum (one per bus).
    var slack: Int
    /// How mixed-up the passenger line is (0 = one bus at a time).
    var interleave: Double
}

/// Builds every level from its number. Each level is made by:
/// 1. scattering buses (and, later on, cones) over the lot,
/// 2. turning or removing buses until the lot can always be emptied,
/// 3. planning a route that digs out buried buses while others wait at the station,
/// 4. writing the passenger line from that plan, and
/// 5. replaying the plan through the real game rules. Levels that do not replay to a win are
///    thrown away, so an impossible level can never be produced.
enum LevelGenerator {
    static let paletteSize = 8

    static func params(for n: Int) -> LevelParams {
        switch Tier.of(level: n) {
        case .tutorial:
            let counts = [2, 3, 3, 4, 4, 5, 5, 5, 6, 6, 6, 7, 7, 7, 8, 8, 8, 9, 9, 9]
            let count = counts[max(0, min(n - 1, counts.count - 1))]
            let size = n < 6 ? 0 : (n < 14 ? 1 : 2)
            return LevelParams(cols: 4 + size, rows: 5 + size, busCount: count,
                               colorCount: n <= 2 ? 2 : (n <= 9 ? 3 : 4),
                               longChance: n <= 3 ? 0.0 : 0.3, deckerChance: 0, obstacles: n >= 16 ? 1 : 0,
                               bays: 5, holdChance: n <= 5 ? 0 : 0.15, depthBias: n <= 5 ? 0 : 0.6,
                               slack: 12, interleave: n <= 8 ? 0 : 0.2)
        case .easy:
            let t = Double(n - 21) / 79
            return LevelParams(cols: 6, rows: t < 0.5 ? 7 : 8, busCount: 9 + Int((t * 5).rounded()),
                               colorCount: t < 0.4 ? 3 : 4, longChance: 0.35, deckerChance: t < 0.5 ? 0 : 0.12,
                               obstacles: t < 0.3 ? 0 : 1, bays: 5, holdChance: 0.2 + 0.15 * t,
                               depthBias: 0.8 + 0.5 * t, slack: 8, interleave: 0.25 + 0.15 * t)
        case .medium:
            let t = Double(n - 101) / 99
            return LevelParams(cols: 7, rows: 8, busCount: 14 + Int((t * 5).rounded()),
                               colorCount: t < 0.5 ? 4 : 5, longChance: 0.4, deckerChance: 0.15,
                               obstacles: t < 0.5 ? 1 : 2, bays: 5, holdChance: 0.35 + 0.15 * t,
                               depthBias: 1.2 + 0.3 * t, slack: 6, interleave: 0.4 + 0.1 * t)
        case .hard:
            let t = Double(n - 201) / 149
            return LevelParams(cols: 7, rows: 9, busCount: 18 + Int((t * 5).rounded()),
                               colorCount: t < 0.5 ? 5 : 6, longChance: 0.45, deckerChance: 0.2,
                               obstacles: t < 0.5 ? 2 : 3, bays: 4, holdChance: 0.5 + 0.1 * t,
                               depthBias: 1.5 + 0.3 * t, slack: 5, interleave: 0.5 + 0.1 * t)
        case .expert:
            let t = min(1.0, Double(n - 351) / 149)
            return LevelParams(cols: 8, rows: 10, busCount: 23 + Int((t * 5).rounded()),
                               colorCount: 6 + Int((t * 2).rounded()), longChance: 0.45, deckerChance: 0.25,
                               obstacles: 3 + Int(t.rounded()), bays: 4, holdChance: 0.6 + 0.1 * t,
                               depthBias: 1.8 + 0.4 * t, slack: 4, interleave: 0.6 + 0.1 * t)
        }
    }

    static func generate(_ n: Int) -> Level {
        let p = params(for: n)
        for attempt in 0..<60 {
            var rng = SeededRandom(seed: seed(n, attempt))
            if let level = attemptLevel(n, p, &rng) { return level }
        }
        // Practically never reached; the simple plan is always valid for a clearable lot.
        for attempt in 60..<400 {
            var rng = SeededRandom(seed: seed(n, attempt))
            var simple = p
            simple.holdChance = 0
            simple.depthBias = 0
            simple.interleave = 0
            if let level = attemptLevel(n, simple, &rng, simplePlan: true) { return level }
        }
        fatalError("Could not build level \(n)")
    }

    private static func seed(_ n: Int, _ attempt: Int) -> UInt64 {
        var s = SeededRandom(seed: UInt64(n) &* 0xD1B5_4A32_D192_ED03 &+ UInt64(attempt) &* 0x8CB9_2BA7_2F3D_8DD7 &+ 0x5EED)
        return s.next()
    }

    // MARK: Layout

    private struct Draft {
        var cols: Int
        var rows: Int
        var buses: [BusSpec] = []
        var obstacles: [GridPoint] = []

        func occupied(_ p: GridPoint) -> Bool {
            obstacles.contains(p) || buses.contains { $0.cells.contains(p) }
        }

        func blockers(of bus: BusSpec, among ids: [Int]) -> [Int] {
            let ray = bus.exitRay(cols: cols, rows: rows)
            return buses.filter { ids.contains($0.id) && $0.id != bus.id && $0.cells.contains(where: { ray.contains($0) }) }.map(\.id)
        }

        func hitsObstacle(_ bus: BusSpec) -> Bool {
            bus.exitRay(cols: cols, rows: rows).contains { obstacles.contains($0) }
        }

        /// Buses that can never leave (greedy removal is exact: leaving never blocks anyone).
        func stuckBuses() -> [Int] {
            var remaining = buses.map(\.id)
            var progress = true
            while progress {
                progress = false
                for b in buses where remaining.contains(b.id) {
                    if !hitsObstacle(b) && blockers(of: b, among: remaining).isEmpty {
                        remaining.removeAll { $0 == b.id }
                        progress = true
                    }
                }
            }
            return remaining
        }
    }

    private static func attemptLevel(_ n: Int, _ p: LevelParams, _ rng: inout SeededRandom,
                                      simplePlan: Bool = false) -> Level? {
        var d = Draft(cols: p.cols, rows: p.rows)

        // Cones stay off the outer ring so they block lanes without sealing an edge.
        var tries = 0
        while d.obstacles.count < p.obstacles && tries < 200 {
            tries += 1
            let o = GridPoint(rng.int(in: 1...(p.cols - 2)), rng.int(in: 1...(p.rows - 2)))
            if !d.obstacles.contains(o) { d.obstacles.append(o) }
        }

        var nextID = 0
        tries = 0
        while d.buses.count < p.busCount && tries < p.busCount * 60 {
            tries += 1
            let length = rng.chance(p.longChance) ? 3 : 2
            let horizontal = rng.chance(0.5)
            let maxX = horizontal ? p.cols - length : p.cols - 1
            let maxY = horizontal ? p.rows - 1 : p.rows - length
            guard maxX >= 0, maxY >= 0 else { continue }
            let x = rng.int(in: 0...maxX), y = rng.int(in: 0...maxY)
            let dir: Direction = horizontal ? (rng.chance(0.5) ? .left : .right) : (rng.chance(0.5) ? .up : .down)
            let bus = BusSpec(id: nextID, color: 0, x: x, y: y, length: length,
                              capacity: BusSpec.capacity(length: length, doubleDecker: length == 3 && rng.chance(p.deckerChance)),
                              direction: dir)
            if bus.cells.contains(where: { d.occupied($0) }) { continue }
            d.buses.append(bus)
            nextID += 1
        }

        // Make the lot clearable: turn stuck buses around, then remove any that are still stuck.
        var flipped: [Int] = []
        var guardCount = 0
        while guardCount < 400 {
            guardCount += 1
            let stuck = d.stuckBuses()
            if stuck.isEmpty { break }
            let id = stuck[rng.int(stuck.count)]
            guard let i = d.buses.firstIndex(where: { $0.id == id }) else { break }
            if !flipped.contains(id) {
                d.buses[i].direction = d.buses[i].direction.opposite
                flipped.append(id)
            } else {
                d.buses.remove(at: i)
            }
        }
        guard d.stuckBuses().isEmpty else { return nil }
        let minimum = max(2, Int(Double(p.busCount) * 0.85))
        guard d.buses.count >= minimum else { return nil }

        // Renumber and paint. Colours are balanced so every colour shows up a similar number of times.
        var palette = Array(0..<paletteSize)
        rng.shuffle(&palette)
        let colorCount = min(p.colorCount, d.buses.count)
        var paints = (0..<d.buses.count).map { palette[$0 % colorCount] }
        rng.shuffle(&paints)
        d.buses.sort { ($0.y, $0.x) < ($1.y, $1.x) }
        for i in d.buses.indices {
            d.buses[i].id = i
            d.buses[i].color = paints[i]
        }

        guard let (order, queue) = simplePlan ? simpleRoute(d) : plannedRoute(d, p, &rng) else { return nil }

        let level = Level(number: n, tier: Tier.of(level: n), cols: p.cols, rows: p.rows,
                          buses: d.buses, obstacles: d.obstacles, queue: queue, baySlots: p.bays,
                          moveLimit: d.buses.count + p.slack, plannedSolution: order)
        return verify(level) ? level : nil
    }

    // MARK: Route & passenger line

    /// One bus at a time, each followed by exactly its own riders. Always valid.
    private static func simpleRoute(_ d: Draft) -> ([Int], [Int])? {
        var remaining = d.buses.map(\.id)
        var order: [Int] = []
        var queue: [Int] = []
        while !remaining.isEmpty {
            guard let b = d.buses.first(where: { remaining.contains($0.id) && !d.hitsObstacle($0) && d.blockers(of: $0, among: remaining).isEmpty }) else { return nil }
            remaining.removeAll { $0 == b.id }
            order.append(b.id)
            queue += Array(repeating: b.color, count: b.capacity)
        }
        return (order, queue)
    }

    private struct Waiting {
        var color: Int
        var free: Int
        var arrival: Int
    }

    private static func plannedRoute(_ d: Draft, _ p: LevelParams, _ rng: inout SeededRandom) -> ([Int], [Int])? {
        var remaining = d.buses.map(\.id)
        var station: [Waiting] = []
        var order: [Int] = []
        var queue: [Int] = []
        var arrival = 0

        func busByID(_ id: Int) -> BusSpec { d.buses.first { $0.id == id }! }

        // Every bus that has to leave before `id` can, in a valid leaving order.
        func chain(_ id: Int) -> [Int] {
            var needed: [Int] = []
            var stack = d.blockers(of: busByID(id), among: remaining)
            while let b = stack.popLast() {
                if needed.contains(b) { continue }
                needed.append(b)
                stack += d.blockers(of: busByID(b), among: remaining)
            }
            var ordered: [Int] = []
            var left = needed.sorted()
            while !left.isEmpty {
                let still = remaining.filter { !ordered.contains($0) }
                guard let next = left.first(where: { d.blockers(of: busByID($0), among: still).isEmpty }) else { return [] }
                ordered.append(next)
                left.removeAll { $0 == next }
            }
            return ordered
        }

        // Adds riders of `color` to the line; they board the earliest waiting bus of that colour.
        func emit(_ color: Int) {
            queue.append(color)
            guard let i = station.indices.filter({ station[$0].color == color && station[$0].free > 0 })
                .min(by: { station[$0].arrival < station[$1].arrival }) else { return }
            station[i].free -= 1
            if station[i].free == 0 { station.remove(at: i) }
        }

        /// Writes `amounts` riders per colour into the line, mixing colours by `interleave`.
        func emitMixed(_ amounts: [(color: Int, count: Int)]) {
            var pool = amounts.filter { $0.count > 0 }
            var current = pool.isEmpty ? 0 : rng.int(pool.count)
            while !pool.isEmpty {
                if current >= pool.count || rng.chance(p.interleave) { current = rng.int(pool.count) }
                let chunk = min(pool[current].count, 1 + rng.int(3))
                for _ in 0..<chunk { emit(pool[current].color) }
                pool[current].count -= chunk
                if pool[current].count == 0 { pool.remove(at: current) }
            }
        }

        func serveOne() {
            guard !station.isEmpty else { return }
            let i = rng.int(station.count)
            emitMixed([(station[i].color, station[i].free)])
        }

        func leave(_ id: Int) {
            remaining.removeAll { $0 == id }
            order.append(id)
            arrival += 1
            let b = busByID(id)
            station.append(Waiting(color: b.color, free: b.capacity, arrival: arrival))
        }

        var safety = 0
        while !remaining.isEmpty {
            safety += 1
            if safety > 1000 { return nil }
            let free = p.bays - station.count
            var candidates: [(id: Int, chain: [Int])] = []
            for id in remaining {
                let c = chain(id)
                if c.count + 1 <= free, (c.isEmpty ? !d.hitsObstacle(busByID(id)) : true) {
                    if c.contains(where: { d.hitsObstacle(busByID($0)) }) || d.hitsObstacle(busByID(id)) { continue }
                    candidates.append((id, c))
                }
            }
            if candidates.isEmpty {
                if station.isEmpty { return nil }
                serveOne()
                continue
            }
            // Weighted pick: deeper (more buried) buses get picked more on harder levels.
            let weights = candidates.map { pow(Double($0.chain.count + 1), p.depthBias) }
            var r = rng.unit() * weights.reduce(0, +)
            var pickIndex = candidates.count - 1
            for (i, w) in weights.enumerated() {
                if r < w { pickIndex = i; break }
                r -= w
            }
            let pick = candidates[pickIndex]
            for b in pick.chain { leave(b) }
            leave(pick.id)

            // Riders for the target bus, plus (sometimes) riders for buses already waiting.
            var amounts: [Int: Int] = [:]
            var colorsInOrder: [Int] = []
            for w in station {
                let isTarget = w.arrival == arrival
                let serve = isTarget || !rng.chance(p.holdChance)
                guard serve else { continue }
                let n = isTarget ? w.free : (rng.chance(0.5) ? w.free : max(1, w.free / 2))
                if amounts[w.color] == nil { colorsInOrder.append(w.color) }
                amounts[w.color, default: 0] += n
            }
            // Never ask for more of a colour than the station can seat right now.
            var batch: [(color: Int, count: Int)] = []
            for c in colorsInOrder {
                let seats = station.filter { $0.color == c }.reduce(0) { $0 + $1.free }
                batch.append((c, min(seats, amounts[c] ?? 0)))
            }
            emitMixed(batch)
        }
        // Everyone still waiting gets their riders at the end.
        var finalBatch: [(color: Int, count: Int)] = []
        for w in station {
            if let i = finalBatch.firstIndex(where: { $0.color == w.color }) {
                finalBatch[i].count += w.free
            } else {
                finalBatch.append((w.color, w.free))
            }
        }
        emitMixed(finalBatch)
        return station.isEmpty ? (order, queue) : nil
    }

    /// Replays the planned route through the real rules: the level is kept only if it wins.
    static func verify(_ level: Level) -> Bool {
        let capacityByColor = level.buses.reduce(into: [Int: Int]()) { $0[$1.color, default: 0] += $1.capacity }
        let riders = level.queue.reduce(into: [Int: Int]()) { $0[$1, default: 0] += 1 }
        guard capacityByColor == riders else { return false }
        var state = GameState(level: level)
        for id in level.plannedSolution {
            guard case .exited = state.tap(busID: id) else { return false }
        }
        return state.status == .won
    }
}

/// Levels are built on demand and cached; every number gives the same level on every device.
@MainActor
final class LevelCatalog {
    static let shared = LevelCatalog()
    static let campaignCount = 500

    private var cache: [Int: Level] = [:]

    func level(_ n: Int) -> Level {
        if let l = cache[n] { return l }
        let l = LevelGenerator.generate(max(1, n))
        cache[n] = l
        return l
    }
}
