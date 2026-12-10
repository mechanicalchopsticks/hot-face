import XCTest

@MainActor
final class LaunchUITests: XCTestCase {
    func testWorkoutProbeLaunchArgumentSelectsDiagnosticScreen() {
        let app = XCUIApplication()
        app.launchEnvironment["HOTFACE_UI_TEST_STORE_ID"] = UUID().uuidString
        app.launchArguments = ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        app.launch()
        XCTAssertTrue(app.tabBars.buttons["Train"].waitForExistence(timeout: 8))

        app.terminate()
        app.launchArguments.append("-workout-probe")
        app.launch()
        XCTAssertTrue(app.staticTexts["0:03 preparation · 0:20 exercise · 0:15 rest"].waitForExistence(timeout: 8))
        XCTAssertFalse(app.tabBars.buttons["Train"].exists)
    }
}
