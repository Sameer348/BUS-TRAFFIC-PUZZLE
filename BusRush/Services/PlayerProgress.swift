import Foundation

struct GameSettings: Codable, Equatable, Sendable {
    var soundOn = true
    var musicOn = true
    var soundVolume: Double = 0.8
    var musicVolume: Double = 0.45
    var hapticsOn = true
    var showMarks = true

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        soundOn = try c.decodeIfPresent(Bool.self, forKey: .soundOn) ?? true
        musicOn = try c.decodeIfPresent(Bool.self, forKey: .musicOn) ?? true
        soundVolume = try c.decodeIfPresent(Double.self, forKey: .soundVolume) ?? 0.8
        musicVolume = try c.decodeIfPresent(Double.self, forKey: .musicVolume) ?? 0.45
        hapticsOn = try c.decodeIfPresent(Bool.self, forKey: .hapticsOn) ?? true
        showMarks = try c.decodeIfPresent(Bool.self, forKey: .showMarks) ?? true
    }
}

struct GameStats: Codable, Equatable, Sendable {
    var gamesPlayed = 0
    var wins = 0
    var losses = 0
    var busesDispatched = 0
    var ridersCarried = 0
    var bumps = 0
    var boostersUsed = 0
    var playSeconds: Double = 0
    var currentStreak = 0
    var bestStreak = 0
    var perfectWins = 0
    var dailyClaims = 0

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        func i(_ k: CodingKeys) throws -> Int { try c.decodeIfPresent(Int.self, forKey: k) ?? 0 }
        gamesPlayed = try i(.gamesPlayed)
        wins = try i(.wins)
        losses = try i(.losses)
        busesDispatched = try i(.busesDispatched)
        ridersCarried = try i(.ridersCarried)
        bumps = try i(.bumps)
        boostersUsed = try i(.boostersUsed)
        playSeconds = try c.decodeIfPresent(Double.self, forKey: .playSeconds) ?? 0
        currentStreak = try i(.currentStreak)
        bestStreak = try i(.bestStreak)
        perfectWins = try i(.perfectWins)
        dailyClaims = try i(.dailyClaims)
    }
}

struct Achievement: Identifiable, Sendable {
    let id: String
    let title: String
    let detail: String
    let target: Int
    let reward: Int
    let symbol: String
    let progress: @Sendable (PlayerProgress) -> Int

    static let all: [Achievement] = [
        Achievement(id: "first_win", title: "First Departure", detail: "Win your first level.", target: 1, reward: 50, symbol: "flag.checkered") { $0.completedCount },
        Achievement(id: "levels_25", title: "Route Rookie", detail: "Complete 25 levels.", target: 25, reward: 150, symbol: "map") { $0.completedCount },
        Achievement(id: "levels_100", title: "Line Manager", detail: "Complete 100 levels.", target: 100, reward: 400, symbol: "signpost.right") { $0.completedCount },
        Achievement(id: "levels_250", title: "Depot Chief", detail: "Complete 250 levels.", target: 250, reward: 800, symbol: "building.2") { $0.completedCount },
        Achievement(id: "levels_500", title: "Transit Legend", detail: "Complete all 500 levels.", target: 500, reward: 2000, symbol: "crown") { $0.completedCount },
        Achievement(id: "stars_100", title: "Star Collector", detail: "Earn 100 stars.", target: 100, reward: 300, symbol: "star.fill") { $0.totalStars },
        Achievement(id: "perfect_20", title: "Smooth Operator", detail: "Win 20 levels without a bump or booster.", target: 20, reward: 300, symbol: "sparkles") { $0.stats.perfectWins },
        Achievement(id: "buses_500", title: "Fleet Sender", detail: "Dispatch 500 full buses.", target: 500, reward: 300, symbol: "bus.fill") { $0.stats.busesDispatched },
        Achievement(id: "riders_5000", title: "People Mover", detail: "Carry 5,000 riders.", target: 5000, reward: 500, symbol: "person.3.fill") { $0.stats.ridersCarried },
        Achievement(id: "streak_10", title: "On Schedule", detail: "Win 10 levels in a row.", target: 10, reward: 250, symbol: "bolt.fill") { $0.stats.bestStreak },
        Achievement(id: "boosters_25", title: "Toolbox", detail: "Use 25 boosters.", target: 25, reward: 150, symbol: "wrench.and.screwdriver.fill") { $0.stats.boostersUsed },
        Achievement(id: "daily_7", title: "Regular Commuter", detail: "Claim 7 daily rewards.", target: 7, reward: 200, symbol: "calendar") { $0.stats.dailyClaims },
    ]
}

enum DailyReward: Sendable, Equatable {
    case coins(Int)
    case booster(BoosterKind, Int)
    case bundle(coins: Int)

    static let cycle: [DailyReward] = [
        .coins(50), .booster(.undo, 2), .coins(80), .booster(.extraSlot, 1),
        .coins(120), .booster(.passengerShuffle, 2), .bundle(coins: 200),
    ]

    var title: String {
        switch self {
        case .coins(let n): return "\(n) coins"
        case .booster(let k, let n): return "\(n)× \(k.title)"
        case .bundle(let n): return "\(n) coins + 1 of every booster"
        }
    }
}

/// Summary of a finished level, shown on the win screen.
struct LevelResult: Equatable, Sendable {
    var level: Int
    var stars: Int
    var coins: Int
    var firstClear: Bool
    var milestoneBonus: Bool
}

/// Everything the game remembers. Stored only on this device.
struct PlayerProgress: Codable, Equatable, Sendable {
    static let startingBoosters = 3

    var highestUnlocked = 1
    var stars: [Int: Int] = [:]
    var coins = 100
    var boosters: [String: Int] = Dictionary(uniqueKeysWithValues: BoosterKind.allCases.map { ($0.rawValue, startingBoosters) })
    var claimedAchievements: [String] = []
    var stats = GameStats()
    var settings = GameSettings()
    var lastDailyClaim: String?
    var dailyIndex = 0
    var theme: BusTheme = .classic
    var hat: RiderHat = .none
    var ownedHats: [RiderHat] = [.none]
    var milestonesClaimed: [Int] = []
    var hasSeenTutorial = false

    init() {}

    init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let d = PlayerProgress()
        highestUnlocked = try c.decodeIfPresent(Int.self, forKey: .highestUnlocked) ?? d.highestUnlocked
        stars = try c.decodeIfPresent([Int: Int].self, forKey: .stars) ?? d.stars
        coins = try c.decodeIfPresent(Int.self, forKey: .coins) ?? d.coins
        boosters = try c.decodeIfPresent([String: Int].self, forKey: .boosters) ?? d.boosters
        claimedAchievements = try c.decodeIfPresent([String].self, forKey: .claimedAchievements) ?? []
        stats = try c.decodeIfPresent(GameStats.self, forKey: .stats) ?? d.stats
        settings = try c.decodeIfPresent(GameSettings.self, forKey: .settings) ?? d.settings
        lastDailyClaim = try c.decodeIfPresent(String.self, forKey: .lastDailyClaim)
        dailyIndex = try c.decodeIfPresent(Int.self, forKey: .dailyIndex) ?? 0
        theme = (try? c.decodeIfPresent(BusTheme.self, forKey: .theme)) ?? .classic
        hat = (try? c.decodeIfPresent(RiderHat.self, forKey: .hat)) ?? .none
        ownedHats = (try? c.decodeIfPresent([RiderHat].self, forKey: .ownedHats)) ?? [.none]
        milestonesClaimed = try c.decodeIfPresent([Int].self, forKey: .milestonesClaimed) ?? []
        hasSeenTutorial = try c.decodeIfPresent(Bool.self, forKey: .hasSeenTutorial) ?? false
    }

    // MARK: Derived

    var totalStars: Int { stars.values.reduce(0, +) }
    var completedCount: Int { stars.count }
    func starsFor(_ level: Int) -> Int { stars[level] ?? 0 }
    func isUnlocked(_ level: Int) -> Bool { level <= highestUnlocked }
    func boosterCount(_ k: BoosterKind) -> Int { boosters[k.rawValue] ?? 0 }
    func isThemeUnlocked(_ t: BusTheme) -> Bool { totalStars >= t.starsNeeded }

    /// Next level to play from the "Play" button.
    var nextLevel: Int { highestUnlocked }

    // MARK: Level results

    static func starsFor(bumps: Int, boostersUsed: Int) -> Int {
        if bumps == 0 && boostersUsed == 0 { return 3 }
        if bumps <= 2 && boostersUsed <= 1 { return 2 }
        return 1
    }

    mutating func recordWin(level: Int, bumps: Int, boostersUsed: Int, buses: Int, riders: Int, seconds: Double) -> LevelResult {
        let earned = PlayerProgress.starsFor(bumps: bumps, boostersUsed: boostersUsed)
        let firstClear = stars[level] == nil
        stars[level] = max(stars[level] ?? 0, earned)
        if level >= highestUnlocked { highestUnlocked = level + 1 }
        var coinsEarned = 10 + earned * 5 + Tier.of(level: level).rawValue * 3
        if firstClear { coinsEarned *= 2 }
        coins += coinsEarned
        stats.gamesPlayed += 1
        stats.wins += 1
        stats.busesDispatched += buses
        stats.ridersCarried += riders
        stats.bumps += bumps
        stats.playSeconds += seconds
        stats.currentStreak += 1
        stats.bestStreak = max(stats.bestStreak, stats.currentStreak)
        if bumps == 0 && boostersUsed == 0 { stats.perfectWins += 1 }

        // Every 25 levels: one of each booster and 100 coins, once.
        var milestone = false
        if level % 25 == 0 && !milestonesClaimed.contains(level) {
            milestonesClaimed.append(level)
            coins += 100
            for k in BoosterKind.allCases { boosters[k.rawValue, default: 0] += 1 }
            milestone = true
        }
        return LevelResult(level: level, stars: earned, coins: coinsEarned, firstClear: firstClear, milestoneBonus: milestone)
    }

    mutating func recordLoss(bumps: Int, buses: Int, riders: Int, seconds: Double) {
        stats.gamesPlayed += 1
        stats.losses += 1
        stats.bumps += bumps
        stats.busesDispatched += buses
        stats.ridersCarried += riders
        stats.playSeconds += seconds
        stats.currentStreak = 0
    }

    // MARK: Boosters & shop

    mutating func consumeBooster(_ k: BoosterKind) -> Bool {
        guard boosterCount(k) > 0 else { return false }
        boosters[k.rawValue] = boosterCount(k) - 1
        stats.boostersUsed += 1
        return true
    }

    mutating func buyBooster(_ k: BoosterKind) -> Bool {
        guard coins >= k.shopPrice else { return false }
        coins -= k.shopPrice
        boosters[k.rawValue, default: 0] += 1
        return true
    }

    mutating func buyHat(_ h: RiderHat) -> Bool {
        if ownedHats.contains(h) { hat = h; return true }
        guard coins >= h.price else { return false }
        coins -= h.price
        ownedHats.append(h)
        hat = h
        return true
    }

    // MARK: Achievements

    func isAchieved(_ a: Achievement) -> Bool { a.progress(self) >= a.target }
    func isClaimed(_ a: Achievement) -> Bool { claimedAchievements.contains(a.id) }
    var claimableAchievements: Int { Achievement.all.filter { isAchieved($0) && !isClaimed($0) }.count }

    mutating func claim(_ a: Achievement) -> Bool {
        guard isAchieved(a), !isClaimed(a) else { return false }
        claimedAchievements.append(a.id)
        coins += a.reward
        return true
    }

    // MARK: Daily reward (local calendar only)

    static func dayKey(_ date: Date, calendar: Calendar = .current) -> String {
        let c = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", c.year ?? 0, c.month ?? 0, c.day ?? 0)
    }

    func canClaimDaily(on date: Date, calendar: Calendar = .current) -> Bool {
        lastDailyClaim != PlayerProgress.dayKey(date, calendar: calendar)
    }

    /// Which day of the 7-day cycle today's claim is (0-based).
    func dailySlot(on date: Date, calendar: Calendar = .current) -> Int {
        guard let last = lastDailyClaim else { return 0 }
        if last == PlayerProgress.dayKey(date, calendar: calendar) { return (dailyIndex + 6) % 7 }
        let yesterday = calendar.date(byAdding: .day, value: -1, to: date) ?? date
        return last == PlayerProgress.dayKey(yesterday, calendar: calendar) ? dailyIndex % 7 : 0
    }

    mutating func claimDaily(on date: Date, calendar: Calendar = .current) -> DailyReward? {
        guard canClaimDaily(on: date, calendar: calendar) else { return nil }
        let slot = dailySlot(on: date, calendar: calendar)
        let reward = DailyReward.cycle[slot]
        switch reward {
        case .coins(let n): coins += n
        case .booster(let k, let n): boosters[k.rawValue, default: 0] += n
        case .bundle(let n):
            coins += n
            for k in BoosterKind.allCases { boosters[k.rawValue, default: 0] += 1 }
        }
        lastDailyClaim = PlayerProgress.dayKey(date, calendar: calendar)
        dailyIndex = slot + 1
        stats.dailyClaims += 1
        return reward
    }
}
