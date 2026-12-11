import Foundation
import Observation
import SpriteKit

/// Owns one play session of a level: the pure `GameState`, undo history, boosters and the scene.
@MainActor
@Observable
final class GameViewModel {
    enum Phase: Equatable {
        case playing
        case paused
        case won(LevelResult)
        case lost(LossReason)
    }

    let levelNumber: Int
    private(set) var state: GameState
    private var history: [GameState] = []
    var phase: Phase = .playing
    private(set) var boostersUsed = 0
    private(set) var isRemovingObstacle = false
    private(set) var isAnimating = false
    var toast: String?
    @ObservationIgnored let scene: GameScene
    @ObservationIgnored private let store: ProgressStore
    @ObservationIgnored private var startedAt = Date()
    @ObservationIgnored private var pausedAt: Date?
    @ObservationIgnored private var pausedTotal: TimeInterval = 0
    @ObservationIgnored private var toastTask: Task<Void, Never>?

    init(level: Int, store: ProgressStore) {
        self.levelNumber = level
        self.store = store
        self.state = GameState(level: LevelCatalog.shared.level(level))
        self.scene = GameScene(size: CGSize(width: 390, height: 844))
        applyLooks()
        scene.model = self
        #if DEBUG
        // Screenshot hook: -BRAutoplay N plays the first N moves of the level's known solution.
        let args = ProcessInfo.processInfo.arguments
        if let i = args.firstIndex(of: "-BRAutoplay"), i + 1 < args.count, let n = Int(args[i + 1]) {
            for id in state.level.plannedSolution.prefix(n) where state.status == .playing {
                history.append(state)
                state.tap(busID: id)
            }
        }
        #endif
    }

    var level: Level { state.level }
    var tier: Tier { level.tier }
    var canUndo: Bool { !history.isEmpty }
    var isTutorial: Bool { tier == .tutorial }
    var autoHint: Bool { levelNumber <= 3 }

    func applyLooks() {
        let p = store.progress
        scene.theme = p.theme
        scene.hat = p.hat
        scene.showMarks = p.settings.showMarks
    }

    // MARK: Moves (called by the scene)

    func tapBus(_ id: Int) -> MoveOutcome? {
        guard phase == .playing, !isAnimating else { return nil }
        let before = state
        let outcome = state.tap(busID: id)
        switch outcome {
        case .ignored:
            return nil
        case .blocked(_, _, let blocker):
            if blocker != .noBaySpace { history.append(before) }
            AudioManager.shared.play(.bump)
            Haptics.error()
        case .exited:
            history.append(before)
            AudioManager.shared.play(.tap, volume: 0.6)
            Haptics.light()
        }
        if history.count > 200 { history.removeFirst() }
        isAnimating = true
        return outcome
    }

    func animationsFinished() {
        isAnimating = false
        checkEnd()
        if phase == .playing && autoHint { showHint() }
    }

    private func checkEnd() {
        switch state.status {
        case .playing:
            break
        case .won:
            let seconds = elapsed()
            var result: LevelResult?
            store.progress = {
                var p = store.progress
                result = p.recordWin(level: levelNumber, bumps: state.bumps, boostersUsed: boostersUsed,
                                     buses: state.departedCount, riders: state.boardedPassengers, seconds: seconds)
                return p
            }()
            AudioManager.shared.play(.win)
            Haptics.success()
            scene.celebrate()
            if let result { phase = .won(result) }
        case .lost(let reason):
            AudioManager.shared.play(.fail)
            Haptics.error()
            phase = .lost(reason)
        }
    }

    private func elapsed() -> TimeInterval {
        Date().timeIntervalSince(startedAt) - pausedTotal
    }

    /// Records an abandoned or failed attempt in the statistics.
    func recordLossIfNeeded() {
        guard case .lost = phase else { return }
        var p = store.progress
        p.recordLoss(bumps: state.bumps, buses: state.departedCount, riders: state.boardedPassengers, seconds: elapsed())
        store.progress = p
    }

    // MARK: Flow

    func pause() {
        guard phase == .playing else { return }
        phase = .paused
        pausedAt = Date()
        scene.isPaused = true
    }

    func resume() {
        guard phase == .paused else { return }
        if let pausedAt { pausedTotal += Date().timeIntervalSince(pausedAt) }
        pausedAt = nil
        phase = .playing
        scene.isPaused = false
    }

    func restart() {
        if case .lost = phase { recordLossIfNeeded() }
        state = GameState(level: level)
        history.removeAll()
        boostersUsed = 0
        isRemovingObstacle = false
        isAnimating = false
        startedAt = Date()
        pausedTotal = 0
        phase = .playing
        scene.isPaused = false
        scene.rebuild()
        if autoHint { showHint() }
    }

    func sceneDidAppear() {
        if autoHint { showHint() }
    }

    // MARK: Boosters

    func count(_ k: BoosterKind) -> Int { store.progress.boosterCount(k) }

    func isAvailable(_ k: BoosterKind) -> Bool {
        switch k {
        case .undo: return canUndo
        case .extraSlot: return state.canAddBay
        case .removeObstacle: return !state.obstacles.isEmpty
        case .passengerShuffle, .busShuffle, .extraMoves: return true
        }
    }

    /// Uses a booster. Returns false (and spends nothing) when it would have no effect.
    @discardableResult
    func use(_ k: BoosterKind) -> Bool {
        guard !isAnimating else { return false }
        let inPlay = phase == .playing
        let canRescue: Bool = {
            if case .lost(let r) = phase {
                return k == .undo || (r == .baysFull && k == .extraSlot) || (r == .outOfMoves && k == .extraMoves)
            }
            return false
        }()
        guard inPlay || canRescue else { return false }
        guard count(k) > 0 else {
            showToast("No \(k.title) left. Earn more in Rewards.")
            return false
        }
        guard isAvailable(k) else {
            showToast(k == .undo ? "Nothing to undo yet." : (k == .removeObstacle ? "No cones on this level." : "Can't use that right now."))
            return false
        }

        switch k {
        case .undo:
            guard let prev = history.popLast() else { return false }
            state = prev
            spend(k)
            phase = .playing
            scene.rebuild()
        case .extraSlot:
            state.addBaySlot()
            spend(k)
            phase = .playing
            scene.rebuild(sparkle: true)
        case .extraMoves:
            state.addMoves(5)
            spend(k)
            if case .lost(.outOfMoves) = phase { phase = .playing }
            if state.status == .playing { phase = .playing }
            scene.rebuild(sparkle: false)
        case .passengerShuffle:
            history.append(state)
            guard let events = state.callMatchingRiders() else {
                history.removeLast()
                showToast("No waiting bus has a seat for anyone in line.")
                return false
            }
            spend(k)
            if events.contains(where: { if case .depart = $0 { return true } else { return false } }) {
                AudioManager.shared.play(.depart)
            }
            scene.rebuild(sparkle: true)
            checkEnd()
        case .busShuffle:
            history.append(state)
            guard state.repaintBuses() else {
                history.removeLast()
                showToast("The buses already match the line.")
                return false
            }
            spend(k)
            scene.repaintBuses()
        case .removeObstacle:
            isRemovingObstacle = true
            scene.highlightObstacles(true)
            showToast("Tap a cone to clear it.")
            return true
        }
        return true
    }

    private func spend(_ k: BoosterKind) {
        var p = store.progress
        _ = p.consumeBooster(k)
        store.progress = p
        boostersUsed += 1
        AudioManager.shared.play(.booster)
        Haptics.medium()
    }

    func removeObstacle(at g: GridPoint) {
        guard isRemovingObstacle else { return }
        history.append(state)
        isRemovingObstacle = false
        scene.highlightObstacles(false)
        if state.removeObstacle(at: g) {
            spend(.removeObstacle)
            scene.blastObstacle(g)
        } else {
            history.removeLast()
        }
    }

    func cancelObstacleRemoval() {
        isRemovingObstacle = false
        scene.highlightObstacles(false)
    }

    // MARK: Hints (tutorial levels)

    func showHint() {
        guard phase == .playing else { return }
        if let id = Solver.hint(for: state) {
            scene.showHint(busID: id)
        } else if !autoHint {
            showToast("No way out from here. Try Undo or Restart.")
        }
    }

    func showToast(_ text: String) {
        toast = text
        toastTask?.cancel()
        toastTask = Task { [weak self] in
            try? await Task.sleep(for: .seconds(2.2))
            guard !Task.isCancelled else { return }
            self?.toast = nil
        }
    }
}
