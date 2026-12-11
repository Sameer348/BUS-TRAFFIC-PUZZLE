import Foundation

/// Depth-first puzzle solver with memoisation of dead positions.
///
/// It works on a compact copy of the game: the buses still in the lot form a 64-bit mask,
/// each bus knows (as a mask) which other buses sit on its road out, and the station is a
/// short list of waiting buses in arrival order. Boarding follows exactly the same rule as
/// `GameState.settle()`.
struct Solver: Sendable {
    struct Result: Sendable {
        let moves: [Int]
        let nodesExplored: Int
    }

    private struct Bay: Hashable {
        var color: UInt8
        var capacity: UInt8
        var filled: UInt8
    }

    private struct Key: Hashable {
        var mask: UInt64
        var queueIndex: Int
        var bays: [Bay]
    }

    private let ids: [Int]
    private let colors: [UInt8]
    private let capacities: [UInt8]
    private let blockMask: [UInt64]
    private let stuckForever: [Bool]
    private let queue: [UInt8]
    private let slots: Int

    init?(state: GameState) {
        let lot = state.lot
        guard lot.count <= 64 else { return nil }
        ids = lot.map(\.id)
        colors = lot.map { UInt8($0.color) }
        capacities = lot.map { UInt8($0.capacity) }
        var masks: [UInt64] = []
        var stuck: [Bool] = []
        for b in lot {
            let ray = b.exitRay(cols: state.level.cols, rows: state.level.rows)
            var m: UInt64 = 0
            for (j, other) in lot.enumerated() where other.id != b.id {
                if other.cells.contains(where: { ray.contains($0) }) { m |= (1 << UInt64(j)) }
            }
            masks.append(m)
            stuck.append(ray.contains { state.obstacles.contains($0) })
        }
        blockMask = masks
        stuckForever = stuck
        queue = state.queue.map { UInt8($0) }
        slots = state.bays.count
        startMask = lot.isEmpty ? 0 : (lot.count == 64 ? UInt64.max : (UInt64(1) << UInt64(lot.count)) - 1)
        startQueueIndex = state.queueIndex
        startBays = state.bays.compactMap { $0 }.sorted { $0.arrival < $1.arrival }
            .map { Bay(color: UInt8($0.color), capacity: UInt8($0.capacity), filled: UInt8($0.filled)) }
    }

    private let startMask: UInt64
    private let startQueueIndex: Int
    private let startBays: [Bay]

    /// Finds a winning order of taps (bus ids), or nil if none exists / the budget ran out.
    static func solve(_ state: GameState, nodeLimit: Int = 400_000) -> Result? {
        guard state.status == .playing, let solver = Solver(state: state) else { return nil }
        return solver.run(nodeLimit: nodeLimit)
    }

    static func solve(level: Level, nodeLimit: Int = 400_000) -> Result? {
        solve(GameState(level: level), nodeLimit: nodeLimit)
    }

    /// The next bus to tap from this position, if the solver can find a win.
    static func hint(for state: GameState, nodeLimit: Int = 150_000) -> Int? {
        solve(state, nodeLimit: nodeLimit)?.moves.first
    }

    private func run(nodeLimit: Int) -> Result? {
        var dead = Set<Key>()
        var path: [Int] = []
        var nodes = 0
        let ok = dfs(mask: startMask, bays: startBays, qi: startQueueIndex,
                     dead: &dead, path: &path, nodes: &nodes, limit: nodeLimit)
        return ok ? Result(moves: path.map { ids[$0] }, nodesExplored: nodes) : nil
    }

    private func settle(_ bays: inout [Bay], _ qi: inout Int) {
        while qi < queue.count {
            let c = queue[qi]
            guard let i = bays.firstIndex(where: { $0.color == c && $0.filled < $0.capacity }) else { return }
            bays[i].filled += 1
            qi += 1
            if bays[i].filled >= bays[i].capacity { bays.remove(at: i) }
        }
    }

    private func dfs(mask: UInt64, bays: [Bay], qi: Int, dead: inout Set<Key>,
                     path: inout [Int], nodes: inout Int, limit: Int) -> Bool {
        if mask == 0 { return bays.isEmpty && qi >= queue.count }
        nodes += 1
        if nodes > limit { return false }
        if bays.count >= slots { return false }
        let key = Key(mask: mask, queueIndex: qi, bays: bays)
        if dead.contains(key) { return false }

        // Upcoming demand, used to order the moves (most useful bus first).
        var firstNeed = [Int](repeating: 10_000, count: 256)
        var budget = [Int](repeating: 0, count: 256)
        for b in bays { budget[Int(b.color)] += Int(b.capacity - b.filled) }
        var pos = 0
        var i = qi
        while i < queue.count && pos < 64 {
            let c = Int(queue[i])
            if budget[c] > 0 { budget[c] -= 1 } else {
                if firstNeed[c] == 10_000 { firstNeed[c] = pos }
                pos += 1
            }
            i += 1
        }

        var candidates: [(score: Int, index: Int)] = []
        var m = mask
        while m != 0 {
            let j = m.trailingZeroBitCount
            m &= m - 1
            if stuckForever[j] || (blockMask[j] & mask) != 0 { continue }
            var score = firstNeed[Int(colors[j])] * 4
            // Prefer buses that unblock others.
            for k in 0..<blockMask.count where (mask >> UInt64(k)) & 1 == 1 && (blockMask[k] >> UInt64(j)) & 1 == 1 {
                score -= 1
            }
            candidates.append((score, j))
        }
        candidates.sort { ($0.score, $0.index) < ($1.score, $1.index) }

        for (_, j) in candidates {
            var nb = bays
            nb.append(Bay(color: colors[j], capacity: capacities[j], filled: 0))
            var nq = qi
            settle(&nb, &nq)
            path.append(j)
            if dfs(mask: mask & ~(UInt64(1) << UInt64(j)), bays: nb, qi: nq,
                   dead: &dead, path: &path, nodes: &nodes, limit: limit) {
                return true
            }
            path.removeLast()
            if nodes > limit { return false }
        }
        dead.insert(key)
        return false
    }
}
