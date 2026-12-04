import AccessibilityIdentifiers
import XCTest

class AlfieUITestCase: XCTestCase {
    private(set) var app: XCUIApplication!
    let timeout: TimeInterval = 5

    override func setUpWithError() throws {
        continueAfterFailure = false
        app = Self.makeApp()
        app.launch()
    }

    override func tearDownWithError() throws {
        app = nil
    }

    static func makeApp() -> XCUIApplication {
        let app = XCUIApplication()
        app.launchEnvironment[UITestSignal.environmentKey] = UITestSignal.enabledValue
        app.launchEnvironment[UITestSignal.bffApiKeyEnvironmentKey] = bffApiKey
        app.launchArguments += ["-AppleLanguages", "(en)", "-AppleLocale", "en_US"]
        return app
    }

    /// `run-integration-tests.sh` exports `TEST_RUNNER_ALFIE_BFF_API_KEY`; xcodebuild strips the prefix.
    static var bffApiKey: String? {
        let value = ProcessInfo.processInfo.environment[UITestSignal.bffApiKeyEnvironmentKey]
        if let value, !value.isEmpty, !value.hasPrefix("$(") {
            return value
        }
        return nil
    }

    func waitFor(
        _ element: XCUIElement,
        timeout: TimeInterval? = nil,
        _ message: String,
        file: StaticString = #filePath,
        line: UInt = #line
    ) {
        XCTAssertTrue(
            element.waitForExistence(timeout: timeout ?? self.timeout),
            message,
            file: file,
            line: line
        )
    }
}

extension TimeInterval {
    /// A cart write is a real round trip to the BFF, so it gets longer than a local UI transition.
    static let bffWrite: TimeInterval = 20
    static let bffRead: TimeInterval = 10
    static let deepLinkRelaunch: TimeInterval = 20
}
