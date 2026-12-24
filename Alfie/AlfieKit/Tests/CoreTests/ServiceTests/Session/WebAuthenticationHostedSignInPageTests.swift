import AlicerceLogging
import AuthenticationServices
@testable import Core
import XCTest

final class WebAuthenticationHostedSignInPageTests: XCTestCase {
    @MainActor
    func test_the_session_is_ephemeral() throws {
        let sut = WebAuthenticationHostedSignInPage(
            callbackHost: "alfie-web.labs.mindera.com",
            callbackPath: "/app/sign-in/callback",
            log: Log.DummyLogger()
        )
        let page = try XCTUnwrap(URL(string: "https://shop.example.com/authentication/login"))

        let session = sut.makeSession(url: page) { _, _ in }

        XCTAssertTrue(session.prefersEphemeralWebBrowserSession)
    }
}
