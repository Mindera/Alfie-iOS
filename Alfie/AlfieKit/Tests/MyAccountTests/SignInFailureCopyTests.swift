import Model
import XCTest
@testable import MyAccount

final class SignInFailureCopyTests: XCTestCase {
    func test_each_failure_shows_its_message() {
        let cases: [(failure: SignInFailure, message: String)] = [
            (.invalidCredentials, "Email or password is incorrect"),
            (.notFinished, "Sign-in didn't finish. Try again."),
            (.rateLimited, "Please wait a moment and try again."),
            (.noConnection, "Check your connection."),
            (.serverError, "We're having trouble reaching our servers. Please try again."),
            (.generic, "Something went wrong."),
        ]

        for (failure, message) in cases {
            XCTAssertEqual(failure.message, message, "\(failure)")
        }
    }

    func test_each_failure_shows_its_title() {
        let cases: [(failure: SignInFailure, title: String)] = [
            (.notFinished, "Oops!"),
            (.rateLimited, "Too many requests"),
            (.noConnection, "No connection"),
            (.serverError, "Service unavailable"),
            (.generic, "Oops!"),
        ]

        for (failure, title) in cases {
            XCTAssertEqual(failure.title, title, "\(failure)")
        }
    }
}
