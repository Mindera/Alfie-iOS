import AccessibilityIdentifiers
import XCTest

final class AccountPage {
    private let app: XCUIApplication

    init(app: XCUIApplication) {
        self.app = app
    }

    // MARK: - Elements

    var tab: XCUIElement {
        app.otherElements[AccessibilityID.TabBar.account]
    }

    var greeting: XCUIElement {
        app.staticTexts[AccessibilityID.Account.greetingLabel]
    }

    var signInRow: XCUIElement {
        app.descendants(matching: .any)[AccessibilityID.Account.signInSection]
    }

    var signOutRow: XCUIElement {
        app.descendants(matching: .any)[AccessibilityID.Account.signOutSection]
    }

    // MARK: - Actions

    @discardableResult
    func open() -> Self {
        tab.tap()
        return self
    }

    @discardableResult
    func tapSignIn() -> Self {
        signInRow.tap()
        return self
    }

    @discardableResult
    func tapSignOut() -> Self {
        signOutRow.tap()
        return self
    }
}
