import AuthenticationServices
@testable import Core
import XCTest

final class WebAuthenticationOutcomeTests: XCTestCase {
    private static let canceledLogin = ASWebAuthenticationSessionError.canceledLogin.rawValue
    private static let presentationContextInvalid = ASWebAuthenticationSessionError.presentationContextInvalid.rawValue

    func test_a_callback_is_returned() throws {
        let callback = try XCTUnwrap(URL(string: "https://alfie-web.labs.mindera.com/app/sign-in/callback?code=c"))

        let result = WebAuthenticationOutcome.result(callback: callback, error: nil)

        XCTAssertEqual(try result.get(), callback)
    }

    func test_a_cancelled_login_without_a_failure_reason_is_the_shopper_closing_the_page() throws {
        let error = NSError(domain: ASWebAuthenticationSessionErrorDomain, code: Self.canceledLogin)

        let result = WebAuthenticationOutcome.result(callback: nil, error: error)

        XCTAssertNil(try result.get())
    }

    func test_a_cancelled_login_with_a_failure_reason_fails_with_that_error() {
        let error = NSError(
            domain: ASWebAuthenticationSessionErrorDomain,
            code: Self.canceledLogin,
            userInfo: [NSLocalizedFailureReasonErrorKey: "Application is not associated with domain"]
        )

        let result = WebAuthenticationOutcome.result(callback: nil, error: error)

        XCTAssertThrowsError(try result.get()) { thrown in
            XCTAssertEqual(thrown as NSError, error)
        }
    }

    func test_any_other_session_error_fails_with_that_error() {
        let error = NSError(domain: ASWebAuthenticationSessionErrorDomain, code: Self.presentationContextInvalid)

        let result = WebAuthenticationOutcome.result(callback: nil, error: error)

        XCTAssertThrowsError(try result.get()) { thrown in
            XCTAssertEqual(thrown as NSError, error)
        }
    }

    func test_neither_a_callback_nor_an_error_fails() {
        let result = WebAuthenticationOutcome.result(callback: nil, error: nil)

        XCTAssertThrowsError(try result.get()) { thrown in
            XCTAssertEqual((thrown as NSError).domain, ASWebAuthenticationSessionErrorDomain)
            XCTAssertEqual((thrown as NSError).code, Self.presentationContextInvalid)
        }
    }
}
