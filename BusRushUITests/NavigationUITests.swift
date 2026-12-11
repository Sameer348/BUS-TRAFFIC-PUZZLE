import XCTest

/// Walks through every screen from the main menu and back.
@MainActor
final class NavigationUITests: XCTestCase {
    private func launch() -> XCUIApplication {
        continueAfterFailure = false
        let app = XCUIApplication()
        app.launchArguments = ["-BRScreen", "menu"]
        app.launch()
        return app
    }

    func testMenuScreensOpenAndClose() {
        let app = launch()
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 10))

        app.buttons["levelsButton"].tap()
        XCTAssertTrue(app.staticTexts["Levels"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()

        app.buttons["statsButton"].tap()
        XCTAssertTrue(app.staticTexts["Statistics"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()

        app.buttons["rewardsButton"].tap()
        XCTAssertTrue(app.staticTexts["Rewards"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()

        app.buttons["settingsButton"].tap()
        XCTAssertTrue(app.staticTexts["Settings"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()

        app.buttons["howToButton"].tap()
        XCTAssertTrue(app.staticTexts["How to Play"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()

        app.buttons["aboutButton"].tap()
        XCTAssertTrue(app.staticTexts["About"].waitForExistence(timeout: 5))
        app.buttons["Back"].tap()

        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 5))
    }

    func testPlayPauseResumeAndGoHome() {
        let app = launch()
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 10))
        app.buttons["playButton"].tap()
        XCTAssertTrue(app.buttons["pauseButton"].waitForExistence(timeout: 10))
        XCTAssertTrue(app.otherElements["gameBoard"].exists || app.descendants(matching: .any)["gameBoard"].exists)
        app.buttons["pauseButton"].tap()
        XCTAssertTrue(app.buttons["resumeButton"].waitForExistence(timeout: 5))
        app.buttons["resumeButton"].tap()
        XCTAssertTrue(app.buttons["resumeButton"].waitForNonExistence(timeout: 5))
        app.buttons["pauseButton"].tap()
        app.buttons["homeButton"].tap()
        XCTAssertTrue(app.buttons["playButton"].waitForExistence(timeout: 5))
    }

    func testSoundAndMusicTogglesOnMenu() {
        let app = launch()
        let sound = app.buttons["soundToggle"]
        if !sound.waitForExistence(timeout: 15) { print(app.debugDescription) }
        XCTAssertTrue(sound.exists)
        let before = sound.label
        sound.tap()
        XCTAssertNotEqual(sound.label, before)
        sound.tap()
        XCTAssertEqual(sound.label, before)
    }
}
