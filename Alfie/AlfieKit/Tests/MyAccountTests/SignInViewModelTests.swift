import Mocks
import Model
import TestUtils
import XCTest
@testable import MyAccount

final class SignInViewModelTests: XCTestCase {
    private var mockSessionService: MockSessionService!
    private var dismissCount: Int!
    private var sut: SignInViewModel!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockSessionService = MockSessionService()
        dismissCount = 0
        sut = SignInViewModel(dependencies: SignInDependencyContainer(sessionService: mockSessionService)) { [unowned self] in
            self.dismissCount += 1
        }
    }

    override func tearDownWithError() throws {
        sut = nil
        mockSessionService = nil
        dismissCount = nil
        try super.tearDownWithError()
    }

    // MARK: - Sign-in method

    func test_state_is_loading_before_the_sign_in_method_is_loaded() {
        XCTAssertTrue(sut.state.isLoading)
    }

    func test_password_sign_in_method_shows_the_form() async {
        mockSessionService.onSignInMethodCalled = { .password }

        await sut.loadSignInMethod()

        XCTAssertEqual(sut.state.value, .password)
    }

    func test_a_failing_sign_in_method_shows_the_failure_for_its_kind() async {
        for row in Self.normalFailures {
            mockSessionService.onSignInMethodCalled = { throw row.error }

            await sut.loadSignInMethod()

            XCTAssertEqual(sut.state.failure, row.failure, "\(row.error.type)")
        }
    }

    func test_loading_the_sign_in_method_asks_the_session_every_time() async {
        var askCount = 0
        mockSessionService.onSignInMethodCalled = {
            askCount += 1
            return .password
        }
        await sut.loadSignInMethod()

        await sut.loadSignInMethod()

        XCTAssertEqual(askCount, 2)
    }

    func test_retrying_after_a_failed_sign_in_method_shows_the_form() async {
        mockSessionService.onSignInMethodCalled = { throw BFFRequestError(type: .generic) }
        await sut.loadSignInMethod()
        mockSessionService.onSignInMethodCalled = { .password }

        await sut.loadSignInMethod()

        XCTAssertEqual(sut.state.value, .password)
    }

    // MARK: - Hosted sign-in

    func test_hosted_sign_in_method_opens_the_platform_page_and_dismisses_once_signed_in() async {
        mockSessionService.onSignInMethodCalled = { .hosted }
        mockSessionService.onSignInOnHostedPageCalled = { "Casey" }

        await sut.loadSignInMethod()

        XCTAssertEqual(mockSessionService.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(dismissCount, 1)
    }

    func test_the_loader_shows_while_the_platform_page_is_open() async {
        let gate = SignInGate()
        let opened = expectation(description: "the platform page opened")
        mockSessionService.onSignInMethodCalled = { .hosted }
        mockSessionService.onSignInOnHostedPageCalled = {
            opened.fulfill()
            await gate.wait()
            return "Casey"
        }

        async let load: Void = sut.loadSignInMethod()
        await fulfillment(of: [opened], timeout: .default)
        let stateWhileOpen = sut.state
        await gate.open()
        await load

        XCTAssertTrue(stateWhileOpen.isLoading)
    }

    func test_loading_the_sign_in_method_while_the_platform_page_is_open_opens_no_second_page() async {
        let gate = SignInGate()
        let opened = expectation(description: "the platform page opened")
        var openCount = 0
        mockSessionService.onSignInMethodCalled = { .hosted }
        mockSessionService.onSignInOnHostedPageCalled = {
            openCount += 1
            guard openCount == 1 else { return "Casey" }
            opened.fulfill()
            await gate.wait()
            return "Casey"
        }
        async let load: Void = sut.loadSignInMethod()
        await fulfillment(of: [opened], timeout: .default)

        await sut.loadSignInMethod()

        await gate.open()
        await load
        XCTAssertEqual(openCount, 1)
    }

    func test_closing_the_platform_page_dismisses_with_no_message() async {
        mockSessionService.onSignInMethodCalled = { .hosted }
        mockSessionService.onSignInOnHostedPageCalled = { nil }

        await sut.loadSignInMethod()

        XCTAssertEqual(dismissCount, 1)
        XCTAssertNil(sut.state.failure)
        XCTAssertEqual(mockSessionService.state, .signedOut)
    }

    func test_a_mismatched_state_shows_that_sign_in_did_not_finish_and_stays_open() async {
        mockSessionService.onSignInMethodCalled = { .hosted }
        mockSessionService.onSignInOnHostedPageCalled = {
            throw BFFRequestError(type: .customer(.loginStateMismatch))
        }

        await sut.loadSignInMethod()

        XCTAssertEqual(sut.state.failure, .notFinished)
        XCTAssertEqual(dismissCount, 0)
    }

    func test_any_other_hosted_sign_in_failure_shows_the_failure_for_its_kind() async {
        mockSessionService.onSignInMethodCalled = { .hosted }
        for row in Self.normalFailures {
            mockSessionService.onSignInOnHostedPageCalled = { throw row.error }

            await sut.loadSignInMethod()

            XCTAssertEqual(sut.state.failure, row.failure, "\(row.error.type)")
            XCTAssertEqual(dismissCount, 0, "\(row.error.type)")
        }
    }

    func test_retrying_a_hosted_sign_in_that_did_not_finish_asks_the_method_and_opens_the_page_again() async {
        var askCount = 0
        var openCount = 0
        mockSessionService.onSignInMethodCalled = {
            askCount += 1
            return .hosted
        }
        mockSessionService.onSignInOnHostedPageCalled = {
            openCount += 1
            throw BFFRequestError(type: .customer(.loginStateMismatch))
        }
        await sut.loadSignInMethod()
        mockSessionService.onSignInOnHostedPageCalled = {
            openCount += 1
            return "Casey"
        }

        await sut.loadSignInMethod()

        XCTAssertEqual(askCount, 2)
        XCTAssertEqual(openCount, 2)
        XCTAssertEqual(dismissCount, 1)
    }

    // MARK: - Form

    func test_sign_in_is_enabled_only_when_both_fields_are_filled_in() {
        let cases: [(email: String, password: String, isEnabled: Bool)] = [
            ("", "", false),
            ("casey@example.com", "", false),
            ("", "secret", false),
            ("   ", "secret", false),
            ("casey@example.com", "secret", true),
            ("not-an-email", "secret", true),
        ]

        for (email, password, isEnabled) in cases {
            sut.email = email
            sut.password = password

            XCTAssertEqual(sut.isSignInEnabled, isEnabled, "email '\(email)' password '\(password)'")
        }
    }

    func test_sign_in_with_an_empty_field_does_not_reach_the_session() async {
        var signInCount = 0
        mockSessionService.onSignInCalled = { _, _ in
            signInCount += 1
            return "Casey"
        }
        sut.email = "casey@example.com"

        await sut.signIn()

        XCTAssertEqual(signInCount, 0)
        XCTAssertEqual(dismissCount, 0)
    }

    // MARK: - Signing in

    func test_sign_in_sends_the_typed_email_and_password_and_dismisses() async {
        var captured: [(email: String, password: String)] = []
        mockSessionService.onSignInCalled = { email, password in
            captured.append((email, password))
            return "Casey"
        }
        sut.email = " casey@example.com "
        sut.password = " secret "

        await sut.signIn()

        XCTAssertEqual(captured.map(\.email), ["casey@example.com"])
        XCTAssertEqual(captured.map(\.password), [" secret "])
        XCTAssertEqual(dismissCount, 1)
        XCTAssertNil(sut.submission)
    }

    func test_invalid_credentials_show_the_invalid_credentials_failure_and_keep_the_form_open() async {
        mockSessionService.onSignInCalled = { _, _ in throw BFFRequestError(type: .customer(.invalidCredentials)) }
        fillInForm()

        await sut.signIn()

        XCTAssertEqual(sut.submission, .error(.invalidCredentials))
        XCTAssertEqual(dismissCount, 0)
        XCTAssertEqual(mockSessionService.state, .signedOut)
    }

    func test_any_other_sign_in_failure_shows_the_failure_for_its_kind() async {
        for row in Self.normalFailures {
            mockSessionService.onSignInCalled = { _, _ in throw row.error }
            fillInForm()

            await sut.signIn()

            XCTAssertEqual(sut.submission, .error(row.failure), "\(row.error.type)")
            XCTAssertEqual(dismissCount, 0, "\(row.error.type)")
        }
    }

    func test_a_sign_in_that_succeeds_after_a_failure_clears_the_failure() async {
        mockSessionService.onSignInCalled = { _, _ in throw BFFRequestError(type: .customer(.invalidCredentials)) }
        fillInForm()
        await sut.signIn()
        mockSessionService.onSignInCalled = { _, _ in "Casey" }

        await sut.signIn()

        XCTAssertNil(sut.submission)
        XCTAssertEqual(dismissCount, 1)
    }

    func test_is_signing_in_while_the_sign_in_is_in_flight() async {
        let gate = SignInGate()
        let started = expectation(description: "sign-in reached the session")
        mockSessionService.onSignInCalled = { _, _ in
            started.fulfill()
            await gate.wait()
            return "Casey"
        }
        fillInForm()

        async let signIn: Void = sut.signIn()
        await fulfillment(of: [started], timeout: .default)
        let submissionWhileInFlight = sut.submission
        await gate.open()
        await signIn

        XCTAssertEqual(submissionWhileInFlight, .loading)
        XCTAssertNil(sut.submission)
    }

    func test_close_dismisses() {
        sut.didTapClose()

        XCTAssertEqual(dismissCount, 1)
    }

    // MARK: - Helpers

    private static let normalFailures: [(error: BFFRequestError, failure: SignInFailure)] = [
        (BFFRequestError(type: .rateLimited(retryAfter: nil)), .rateLimited),
        (BFFRequestError(type: .noInternet), .noConnection),
        (BFFRequestError(type: .serverError(status: 503)), .serverError),
        (BFFRequestError(type: .timeout), .generic),
        (BFFRequestError(type: .generic), .generic),
    ]

    private func fillInForm() {
        sut.email = "casey@example.com"
        sut.password = "secret"
    }
}

private actor SignInGate {
    private var isOpen = false
    private var waiter: CheckedContinuation<Void, Never>?

    func wait() async {
        guard !isOpen else { return }
        await withCheckedContinuation { waiter = $0 }
    }

    func open() {
        isOpen = true
        waiter?.resume()
        waiter = nil
    }
}
