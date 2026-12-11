import XCTest
@testable import BusRush

final class ProgressTests: XCTestCase {
    func testWinUnlocksNextLevelAndAwardsStarsAndCoins() {
        var p = PlayerProgress()
        let coins = p.coins
        let r = p.recordWin(level: 1, bumps: 0, boostersUsed: 0, buses: 2, riders: 8, seconds: 30)
        XCTAssertEqual(r.stars, 3)
        XCTAssertTrue(r.firstClear)
        XCTAssertEqual(p.highestUnlocked, 2)
        XCTAssertEqual(p.coins, coins + r.coins)
        XCTAssertEqual(p.stats.perfectWins, 1)
        // Replaying with a worse result never lowers stars, and the first-clear bonus is gone.
        let r2 = p.recordWin(level: 1, bumps: 5, boostersUsed: 2, buses: 2, riders: 8, seconds: 30)
        XCTAssertEqual(r2.stars, 1)
        XCTAssertFalse(r2.firstClear)
        XCTAssertEqual(p.starsFor(1), 3)
        XCTAssertEqual(p.highestUnlocked, 2)
    }

    func testStarRules() {
        XCTAssertEqual(PlayerProgress.starsFor(bumps: 0, boostersUsed: 0), 3)
        XCTAssertEqual(PlayerProgress.starsFor(bumps: 2, boostersUsed: 0), 2)
        XCTAssertEqual(PlayerProgress.starsFor(bumps: 0, boostersUsed: 1), 2)
        XCTAssertEqual(PlayerProgress.starsFor(bumps: 3, boostersUsed: 0), 1)
    }

    func testMilestoneEvery25Levels() {
        var p = PlayerProgress()
        let undo = p.boosterCount(.undo)
        let r = p.recordWin(level: 25, bumps: 0, boostersUsed: 0, buses: 1, riders: 4, seconds: 1)
        XCTAssertTrue(r.milestoneBonus)
        XCTAssertEqual(p.boosterCount(.undo), undo + 1)
        XCTAssertFalse(p.recordWin(level: 25, bumps: 0, boostersUsed: 0, buses: 1, riders: 4, seconds: 1).milestoneBonus)
    }

    func testLossResetsStreak() {
        var p = PlayerProgress()
        _ = p.recordWin(level: 1, bumps: 0, boostersUsed: 0, buses: 1, riders: 4, seconds: 1)
        _ = p.recordWin(level: 2, bumps: 0, boostersUsed: 0, buses: 1, riders: 4, seconds: 1)
        p.recordLoss(bumps: 1, buses: 0, riders: 0, seconds: 5)
        XCTAssertEqual(p.stats.currentStreak, 0)
        XCTAssertEqual(p.stats.bestStreak, 2)
        XCTAssertEqual(p.stats.losses, 1)
    }

    func testBoosterConsumptionAndShop() {
        var p = PlayerProgress()
        p.boosters[BoosterKind.extraSlot.rawValue] = 1
        XCTAssertTrue(p.consumeBooster(.extraSlot))
        XCTAssertFalse(p.consumeBooster(.extraSlot))
        p.coins = BoosterKind.extraSlot.shopPrice
        XCTAssertTrue(p.buyBooster(.extraSlot))
        XCTAssertEqual(p.coins, 0)
        XCTAssertFalse(p.buyBooster(.extraSlot))
    }

    func testHatsAndThemes() {
        var p = PlayerProgress()
        p.coins = 250
        XCTAssertTrue(p.buyHat(.cap))
        XCTAssertEqual(p.hat, .cap)
        XCTAssertEqual(p.coins, 50)
        XCTAssertFalse(p.buyHat(.crown))
        XCTAssertTrue(p.buyHat(.none))
        XCTAssertTrue(p.isThemeUnlocked(.classic))
        XCTAssertFalse(p.isThemeUnlocked(.neon))
    }

    func testDailyRewardOncePerDayAndStreak() {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(identifier: "UTC")!
        let day1 = Date(timeIntervalSince1970: 1_700_000_000)
        let day2 = cal.date(byAdding: .day, value: 1, to: day1)!
        let day5 = cal.date(byAdding: .day, value: 4, to: day1)!
        var p = PlayerProgress()
        XCTAssertEqual(p.claimDaily(on: day1, calendar: cal), DailyReward.cycle[0])
        XCTAssertNil(p.claimDaily(on: day1, calendar: cal), "only once per day")
        XCTAssertEqual(p.claimDaily(on: day2, calendar: cal), DailyReward.cycle[1])
        XCTAssertEqual(p.claimDaily(on: day5, calendar: cal), DailyReward.cycle[0], "missed days restart the cycle")
        XCTAssertEqual(p.stats.dailyClaims, 3)
    }

    func testAchievementsClaimOnce() throws {
        var p = PlayerProgress()
        let first = try XCTUnwrap(Achievement.all.first { $0.id == "first_win" })
        XCTAssertFalse(p.claim(first))
        _ = p.recordWin(level: 1, bumps: 0, boostersUsed: 0, buses: 1, riders: 4, seconds: 1)
        let coins = p.coins
        XCTAssertTrue(p.claim(first))
        XCTAssertEqual(p.coins, coins + first.reward)
        XCTAssertFalse(p.claim(first))
    }

    @MainActor
    func testSaveAndLoadRoundTrip() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("progress-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = ProgressStore(fileURL: url)
        var p = store.progress
        _ = p.recordWin(level: 1, bumps: 1, boostersUsed: 0, buses: 2, riders: 8, seconds: 12)
        p.settings.musicOn = false
        p.theme = .pastel
        store.progress = p
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path))
        let reloaded = ProgressStore(fileURL: url)
        XCTAssertEqual(reloaded.progress, p)
    }

    func testOldOrPartialSaveFilesStillLoad() throws {
        let json = #"{"highestUnlocked": 12, "coins": 345}"#
        let p = try JSONDecoder().decode(PlayerProgress.self, from: Data(json.utf8))
        XCTAssertEqual(p.highestUnlocked, 12)
        XCTAssertEqual(p.coins, 345)
        XCTAssertEqual(p.boosterCount(.undo), PlayerProgress.startingBoosters)
        XCTAssertTrue(p.settings.soundOn)
    }

    @MainActor
    func testCorruptSaveFallsBackToFreshProgress() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("bad-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: url) }
        try Data("not json".utf8).write(to: url)
        XCTAssertEqual(ProgressStore(fileURL: url).progress, PlayerProgress())
    }
}

/// Automated part of the privacy audit: the built app must ask for nothing and ship no trackers.
final class PrivacyTests: XCTestCase {
    private var appBundle: Bundle {
        Bundle(for: GameScene.self)
    }

    func testNoPermissionPromptsOrBackgroundModes() {
        let info = appBundle.infoDictionary ?? [:]
        let usageKeys = info.keys.filter { $0.hasSuffix("UsageDescription") }
        XCTAssertTrue(usageKeys.isEmpty, "unexpected permission keys: \(usageKeys)")
        XCTAssertNil(info["UIBackgroundModes"])
        XCTAssertNil(info["NSAppTransportSecurity"])
        XCTAssertNil(info["NSUserTrackingUsageDescription"])
        XCTAssertNil(info["GADApplicationIdentifier"])
        XCTAssertNil(info["SKAdNetworkItems"])
    }

    func testPrivacyManifestDeclaresNoTrackingOrCollection() throws {
        let url = try XCTUnwrap(appBundle.url(forResource: "PrivacyInfo", withExtension: "xcprivacy"))
        let plist = try XCTUnwrap(PropertyListSerialization.propertyList(from: Data(contentsOf: url), format: nil) as? [String: Any])
        XCTAssertEqual(plist["NSPrivacyTracking"] as? Bool, false)
        XCTAssertEqual((plist["NSPrivacyTrackingDomains"] as? [Any])?.count, 0)
        XCTAssertEqual((plist["NSPrivacyCollectedDataTypes"] as? [Any])?.count, 0)
    }

    func testNoThirdPartyFrameworksAreEmbedded() throws {
        let frameworks = appBundle.bundleURL.appendingPathComponent("Frameworks")
        let contents = (try? FileManager.default.contentsOfDirectory(atPath: frameworks.path)) ?? []
        // Only Swift runtime / test support libraries may appear in a debug test build.
        let thirdParty = contents.filter { !$0.hasPrefix("libswift") && !$0.hasPrefix("libXCTest") && !$0.hasPrefix("XCTest") && !$0.hasPrefix("Testing") && !$0.hasPrefix("lib_Testing") && !$0.hasPrefix("XCUI") }
        XCTAssertTrue(thirdParty.isEmpty, "embedded frameworks: \(thirdParty)")
    }

    func testAllGameContentIsBundled() {
        for s in Sound.allCases {
            XCTAssertNotNil(appBundle.url(forResource: s.rawValue, withExtension: "wav"), s.rawValue)
        }
        XCTAssertNotNil(appBundle.url(forResource: "music", withExtension: "m4a"))
    }

    @MainActor
    func testLevelsNeedNoNetwork() {
        // Levels are computed on device from their number; nothing is downloaded.
        XCTAssertEqual(LevelCatalog.shared.level(321).number, 321)
    }
}
