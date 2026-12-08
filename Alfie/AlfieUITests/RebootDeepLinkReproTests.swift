import AccessibilityIdentifiers
import TestSeed
import XCTest

final class RebootDeepLinkReproTests: AlfieUITestCase {
    func testProductDeepLinkStillOpensAfterAnEndpointReboot() throws {
        let pdp = ProductDetailsPage(app: app)
        let accountTab = app.otherElements[AccessibilityID.TabBar.account]

        XCTContext.runActivity(named: "Control: the deep link opens the PDP before any reboot") { _ in
            waitFor(accountTab, "The tabs should be on screen")
            openProductLinkInRunningApp()
            pdp.assertVisible(timeout: .deepLinkRelaunch)
            pdp.tapBack()
            waitFor(accountTab, "Back should return to the tabs")
        }

        XCTContext.runActivity(named: "Settings → Environment → Save and Restart") { _ in
            accountTab.tap()
            let settings = app.descendants(matching: .any)[AccessibilityID.Account.settingsSection]
            waitFor(settings, "The Account tab should list Settings")
            settings.tap()

            let environment = app.staticTexts["Environment"]
            waitFor(environment, "The debug menu should list Environment")
            environment.tap()

            let custom = app.staticTexts["Custom"]
            waitFor(custom, "The endpoint list should offer Custom")
            custom.tap()

            let urlField = app.textFields.firstMatch
            waitFor(urlField, "The custom URL field should be on screen")
            urlField.tap()
            let existing = (urlField.value as? String) ?? ""
            urlField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: existing.count))
            urlField.typeText("http://127.0.0.1:3000/")

            let save = app.buttons["Save and Restart"]
            waitFor(save, "Save and Restart should be on screen")
            save.tap()
        }

        XCTContext.runActivity(named: "Wait out the 5 s reboot delay and return to the tabs") { _ in
            Thread.sleep(forTimeInterval: 9)
            if !accountTab.isHittable, app.navigationBars.buttons.firstMatch.exists {
                app.navigationBars.buttons.firstMatch.tap()
            }
            waitFor(accountTab, timeout: 15, "The tabs should be on screen after the reboot")
        }

        XCTContext.runActivity(named: "The same deep link should open the PDP after the reboot") { _ in
            openProductLinkInRunningApp()
            pdp.assertVisible(timeout: .deepLinkRelaunch)
        }
    }

    private func openProductLinkInRunningApp() {
        let url = URL(string: "alfie://alfie.target/product/\(SeedAnchors.Products.default)")!
        XCUIDevice.shared.system.open(url)
    }
}
