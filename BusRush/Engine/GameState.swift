import Foundation

/// A bus waiting at the pickup station.
struct BayBus: Codable, Hashable, Sendable {
    var busID: Int
    var color: Int
    var capacity: Int
    var length: Int
    var filled: Int
    /// Order of arrival. When two waiting buses share a colour, the earlier one fills first.
    var arrival: Int

    var freeSeats: Int { capacity - filled }
}

enum LossReason: String, Codable, Sendable {
    case baysFull
    case outOfMoves
}

enum GameStatus: Equatable, Sendable {
    case playing
    case won
    case lost(LossReason)
}

enum SettleEvent: Equatable, Sendable {
    /// A passenger of `color` took seat number `seat` (0-based) in the bus in bay `slot`.
    case board(slot: Int, busID: Int, color: Int, seat: Int)
    /// The bus in `slot` is full and drives away.
    case depart(slot: Int, busID: Int)
}

enum Blocker: Equatable, Sendable {
    case bus(Int)
    case obstacle(GridPoint)
    case noBaySpace
}

enum MoveOutcome: Equatable, Sendable {
    case exited(busID: Int, slot: Int, events: [SettleEvent])
    /// The bus could only roll `freeCells` cells before hitting `blocker`.
    case blocked(busID: Int, freeCells: Int, blocker: Blocker)
    case ignored
}

/// The full, pure game model. Value type: copying it is how undo works.
struct GameState: Sendable {
    let level: Level
    private(set) var lot: [BusSpec]
    private(set) var obstacles: [GridPoint]
    private(set) var bays: [BayBus?]
    private(set) var queue: [Int]
    private(set) var queueIndex: Int = 0
    private(set) var movesUsed: Int = 0
    private(set) var moveLimit: Int
    private(set) var bumps: Int = 0
    private(set) var arrivalCounter: Int = 0
    private(set) var departedCount: Int = 0
    private(set) var status: GameStatus = .playing

    init(level: Level) {
        self.level = level
        self.lot = level.buses.sorted { $0.id < $1.id }
        self.obstacles = level.obstacles
        self.bays = Array(repeating: nil, count: level.baySlots)
        self.queue = level.queue
        self.moveLimit = level.moveLimit
    }

    // MARK: Queries

    var totalPassengers: Int { queue.count }
    var boardedPassengers: Int { queueIndex }
    var remainingPassengers: Int { queue.count - queueIndex }
    var frontColor: Int? { queueIndex < queue.count ? queue[queueIndex] : nil }
    var movesLeft: Int { max(0, moveLimit - movesUsed) }
    var freeBayCount: Int { bays.filter { $0 == nil }.count }
    var upcomingQueue: ArraySlice<Int> { queue[queueIndex...] }

    func bus(_ id: Int) -> BusSpec? { lot.first { $0.id == id } }

    func busID(at p: GridPoint) -> Int? {
        lot.first { $0.cells.contains(p) }?.id
    }

    /// The first thing in the way of `bus`, and how many free cells lie before it.
    func firstBlocker(for bus: BusSpec) -> (blocker: Blocker, freeCells: Int)? {
        let ray = bus.exitRay(cols: level.cols, rows: level.rows)
        for (i, p) in ray.enumerated() {
            if obstacles.contains(p) { return (.obstacle(p), i) }
            if let other = busID(at: p) { return (.bus(other), i) }
        }
        return nil
    }

    func canExit(_ id: Int) -> Bool {
        guard let b = bus(id) else { return false }
        return firstBlocker(for: b) == nil
    }

    var exitableBusIDs: [Int] { lot.filter { firstBlocker(for: $0) == nil }.map(\.id) }

    // MARK: Moves

    /// Tap a bus: it drives forward. If the road is clear it leaves the lot and parks in the
    /// first free bay; otherwise it bumps into whatever is in the way (that costs a move).
    @discardableResult
    mutating func tap(busID: Int) -> MoveOutcome {
        guard status == .playing, let idx = lot.firstIndex(where: { $0.id == busID }) else { return .ignored }
        let bus = lot[idx]
        if let hit = firstBlocker(for: bus) {
            movesUsed += 1
            bumps += 1
            evaluate()
            return .blocked(busID: busID, freeCells: hit.freeCells, blocker: hit.blocker)
        }
        guard let slot = bays.firstIndex(where: { $0 == nil }) else {
            return .blocked(busID: busID, freeCells: bus.exitRay(cols: level.cols, rows: level.rows).count, blocker: .noBaySpace)
        }
        lot.remove(at: idx)
        movesUsed += 1
        arrivalCounter += 1
        bays[slot] = BayBus(busID: bus.id, color: bus.color, capacity: bus.capacity,
                            length: bus.length, filled: 0, arrival: arrivalCounter)
        let events = settle()
        evaluate()
        return .exited(busID: busID, slot: slot, events: events)
    }

    /// Board passengers from the front of the line while any waiting bus matches them.
    mutating func settle() -> [SettleEvent] {
        var events: [SettleEvent] = []
        while queueIndex < queue.count {
            let color = queue[queueIndex]
            var best: Int?
            for (i, b) in bays.enumerated() {
                guard let b, b.color == color, b.filled < b.capacity else { continue }
                if let cur = best, let curBus = bays[cur], curBus.arrival <= b.arrival { continue }
                best = i
            }
            guard let slot = best, var bay = bays[slot] else { break }
            bay.filled += 1
            queueIndex += 1
            events.append(.board(slot: slot, busID: bay.busID, color: color, seat: bay.filled - 1))
            if bay.filled >= bay.capacity {
                bays[slot] = nil
                departedCount += 1
                events.append(.depart(slot: slot, busID: bay.busID))
            } else {
                bays[slot] = bay
            }
        }
        return events
    }

    mutating func evaluate() {
        if status == .won { return }
        if lot.isEmpty && bays.allSatisfy({ $0 == nil }) && queueIndex >= queue.count {
            status = .won
        } else if !bays.contains(where: { $0 == nil }) {
            status = .lost(.baysFull)
        } else if movesUsed >= moveLimit {
            status = .lost(.outOfMoves)
        } else {
            status = .playing
        }
    }
}

// MARK: - Boosters

enum BoosterKind: String, Codable, CaseIterable, Sendable, Identifiable {
    case undo, extraSlot, passengerShuffle, busShuffle, removeObstacle, extraMoves

    var id: String { rawValue }

    var title: String {
        switch self {
        case .undo: return "Undo"
        case .extraSlot: return "Extra Bay"
        case .passengerShuffle: return "Call Riders"
        case .busShuffle: return "Repaint"
        case .removeObstacle: return "Clear Cone"
        case .extraMoves: return "+5 Moves"
        }
    }

    var detail: String {
        switch self {
        case .undo: return "Take back your last move."
        case .extraSlot: return "Open one more pickup bay for this level."
        case .passengerShuffle: return "Riders who match a waiting bus step to the front of the line."
        case .busShuffle: return "Repaint buses that can leave right now in the colours the line needs next."
        case .removeObstacle: return "Tap a cone or barrier to clear it away."
        case .extraMoves: return "Add five more moves."
        }
    }

    var symbol: String {
        switch self {
        case .undo: return "arrow.uturn.backward"
        case .extraSlot: return "plus.rectangle.on.rectangle"
        case .passengerShuffle: return "person.3.sequence.fill"
        case .busShuffle: return "paintbrush.fill"
        case .removeObstacle: return "hammer.fill"
        case .extraMoves: return "plus.circle.fill"
        }
    }

    var shopPrice: Int {
        switch self {
        case .undo: return 60
        case .extraSlot: return 150
        case .passengerShuffle: return 120
        case .busShuffle: return 120
        case .removeObstacle: return 90
        case .extraMoves: return 80
        }
    }
}

extension GameState {
    static let maxBays = 7

    var canAddBay: Bool { bays.count < GameState.maxBays && status != .won }

    @discardableResult
    mutating func addBaySlot() -> Bool {
        guard canAddBay else { return false }
        bays.append(nil)
        evaluate()
        return true
    }

    mutating func addMoves(_ n: Int) {
        moveLimit += n
        evaluate()
    }

    @discardableResult
    mutating func removeObstacle(at p: GridPoint) -> Bool {
        guard let i = obstacles.firstIndex(of: p) else { return false }
        obstacles.remove(at: i)
        return true
    }

    /// Riders whose colour matches a free seat at the station move to the front of the line.
    /// Returns the boarding events, or nil when nobody could be helped.
    mutating func callMatchingRiders() -> [SettleEvent]? {
        var budget: [Int: Int] = [:]
        for case let b? in bays { budget[b.color, default: 0] += b.freeSeats }
        var front: [Int] = []
        var rest: [Int] = []
        for c in queue[queueIndex...] {
            if let n = budget[c], n > 0 {
                budget[c] = n - 1
                front.append(c)
            } else {
                rest.append(c)
            }
        }
        guard !front.isEmpty else { return nil }
        queue = Array(queue[..<queueIndex]) + front + rest
        let events = settle()
        evaluate()
        return events
    }

    /// Recolours parked buses (within groups of equal size, so the colour totals still match the
    /// riders) so that buses with a clear road get the colours the line needs soonest.
    @discardableResult
    mutating func repaintBuses() -> Bool {
        // Riders still needing a bus that is not already waiting at the station, in order.
        var budget: [Int: Int] = [:]
        for case let b? in bays { budget[b.color, default: 0] += b.freeSeats }
        var urgency: [Int: Int] = [:]
        var pos = 0
        for c in queue[queueIndex...] {
            if let n = budget[c], n > 0 { budget[c] = n - 1; continue }
            if urgency[c] == nil { urgency[c] = pos }
            pos += 1
        }
        let exitable = Set(exitableBusIDs)
        var changed = false
        var keys: [Int] = []
        for b in lot where !keys.contains(b.capacity * 10 + b.length) { keys.append(b.capacity * 10 + b.length) }
        for key in keys {
            let idxs = lot.indices.filter { lot[$0].capacity * 10 + lot[$0].length == key }
            let colors = idxs.map { lot[$0].color }.sorted { (urgency[$0] ?? Int.max, $0) < (urgency[$1] ?? Int.max, $1) }
            let ordered = idxs.filter { exitable.contains(lot[$0].id) } + idxs.filter { !exitable.contains(lot[$0].id) }
            for (i, li) in ordered.enumerated() where lot[li].color != colors[i] {
                lot[li].color = colors[i]
                changed = true
            }
        }
        return changed
    }
}
