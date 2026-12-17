import AccessibilityIdentifiers
import XCTest

final class SignInPage {
    private let app: XCUIApplication

    init(app: XCUIApplication) {
        self.app = app
    }

    // MARK: - Elements

    var emailField: XCUIElement {
        app.textFields[AccessibilityID.SignIn.emailTextField]
    }

    var passwordField: XCUIElement {
        app.secureTextFields[AccessibilityID.SignIn.passwordTextField]
    }

    var signInButton: XCUIElement {
        app.buttons[AccessibilityID.SignIn.signInButton]
    }

    var failure: XCUIElement {
        app.staticTexts[AccessibilityID.SignIn.failureLabel]
    }

    /// iOS's own sheet, shown over the app after a password sign-in; the app is pinned to `en`.
    var savePasswordDeclineButton: XCUIElement {
        app.buttons["Not Now"]
    }

    // MARK: - Actions

    @discardableResult
    func declineSavingPasswordIfAsked(timeout: TimeInterval = 3) -> Self {
        if savePasswordDeclineButton.waitForExistence(timeout: timeout) {
            savePasswordDeclineButton.tap()
        }
        return self
    }

    @discardableResult
    func signIn(email: String, password: String) -> Self {
        emailField.tap()
        emailField.typeText(email)
        passwordField.tap()
        passwordField.typeText(password)
        signInButton.tap()
        return self
    }

    @discardableResult
    func replacePassword(with password: String) -> Self {
        passwordField.tap()
        let typedLength = (passwordField.value as? String)?.count ?? 0
        passwordField.typeText(String(repeating: XCUIKeyboardKey.delete.rawValue, count: typedLength) + password)
        signInButton.tap()
        return self
    }
}
