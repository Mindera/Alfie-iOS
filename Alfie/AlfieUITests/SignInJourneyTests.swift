import AccessibilityIdentifiers
import TestSeed
import XCTest

final class SignInJourneyTests: AlfieUITestCase {
    func testSignInAndSignOutJourney() throws {
        let account = AccountPage(app: app)
        let signIn = SignInPage(app: app)

        XCTContext.runActivity(named: "The Account tab offers sign-in to a signed-out Shopper") { _ in
            waitFor(account.tab, "The tab bar should show the Account tab")
            account.open()
            waitFor(account.signInRow, "A signed-out Shopper should see the Sign in row")
            XCTAssertFalse(account.greeting.exists, "A signed-out Shopper should see no greeting")
        }

        XCTContext.runActivity(named: "A wrong password keeps the Shopper on the form") { _ in
            account.tapSignIn()
            waitFor(signIn.emailField, timeout: .bffRead, "The Mock BFF should offer the password form")
            signIn.signIn(email: SeedAnchors.Customers.Default.email, password: "wrong-password")
            waitFor(signIn.failure, timeout: .bffWrite, "A wrong password should show the failure message")
        }

        XCTContext.runActivity(named: "The right password signs the Customer in") { _ in
            signIn.replacePassword(with: SeedAnchors.Customers.password)
            waitFor(account.signOutRow, timeout: .bffWrite, "Signing in should close the form and offer Sign out")
            signIn.declineSavingPasswordIfAsked()
            waitFor(account.greeting, "A signed-in Customer should be greeted")
            XCTAssertTrue(
                account.greeting.label.contains(SeedAnchors.Customers.Default.firstName),
                "The greeting should name the Customer"
            )
        }

        XCTContext.runActivity(named: "Signing out returns to the signed-out Account tab") { _ in
            account.tapSignOut()
            waitFor(account.signInRow, timeout: .bffWrite, "Signing out should offer Sign in again")
            XCTAssertFalse(account.greeting.exists, "The greeting should go once signed out")
        }
    }
}
