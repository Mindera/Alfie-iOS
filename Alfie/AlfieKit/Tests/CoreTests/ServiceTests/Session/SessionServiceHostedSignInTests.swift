@testable import Core
import Foundation
import Mocks
import Model
import XCTest

final class SessionServiceHostedSignInTests: XCTestCase {
    private static let startOperation = "CustomerLoginStartMutation"
    private static let completeOperation = "CustomerLoginCompleteMutation"
    private static let meOperation = "MeQuery"
    private static let platformPage = "https://shop.example.com/authentication/login?state=issued-state"
    private static let callback = "https://alfie-web.labs.mindera.com/app/sign-in/callback"

    private var store: InMemoryCustomerSessionStore!
    private var bffClient: BFFClientService!
    private var hostedSignInPage: MockHostedSignInPage!
    private var sut: SessionService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = InMemoryCustomerSessionStore()
        hostedSignInPage = MockHostedSignInPage()
        bffClient = try .overStubbedGraphQL(apiKey: "api-key", customerSessionStore: store)
        sut = SessionService(
            bffClient: bffClient,
            store: store,
            hostedSignInPage: hostedSignInPage,
            analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
            now: { .distantPast },
            notificationCenter: .init()
        )
    }

    override func tearDownWithError() throws {
        StubGraphQLProtocol.reset()
        sut = nil
        bffClient = nil
        hostedSignInPage = nil
        store = nil
        try super.tearDownWithError()
    }

    // MARK: - Completing

    func test_completing_on_the_platform_page_signs_in_as_the_customer() async throws {
        stubStart()
        stubSuccessfulCompletion()
        shopperReturns(on: "\(Self.callback)?code=returned-code&state=returned-state")

        try await sut.signInOnHostedPage()

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
    }

    func test_hosted_sign_in_opens_the_page_the_bff_started() async throws {
        stubStart()
        stubSuccessfulCompletion()
        var openedPages: [String] = []
        hostedSignInPage.onOpenCalled = { page in
            openedPages.append(page.absoluteString)
            return URL(string: "\(Self.callback)?code=returned-code&state=returned-state")
        }

        try await sut.signInOnHostedPage()

        XCTAssertEqual(openedPages, [Self.platformPage])
    }

    func test_hosted_sign_in_completes_with_the_code_and_state_of_the_callback_then_asks_me() async throws {
        stubStart()
        stubSuccessfulCompletion()
        shopperReturns(on: "\(Self.callback)?state=returned-state&code=returned-code")

        try await sut.signInOnHostedPage()

        let requests = StubGraphQLProtocol.sentRequests
        XCTAssertEqual(
            requests.map(\.operationName),
            [Self.startOperation, Self.completeOperation, Self.meOperation]
        )
        XCTAssertEqual(requests.dropFirst().first?.body.contains(#""code":"returned-code""#), true)
        XCTAssertEqual(requests.dropFirst().first?.body.contains(#""state":"returned-state""#), true)
    }

    func test_calls_after_a_hosted_sign_in_send_the_customer_token() async throws {
        stubStart()
        stubSuccessfulCompletion()
        shopperReturns(on: "\(Self.callback)?code=returned-code&state=returned-state")
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        try await sut.signInOnHostedPage()

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(
            StubGraphQLProtocol.sentRequests.map(\.authorization),
            ["Bearer api-key", "Bearer api-key", "Bearer customer-token", "Bearer customer-token"]
        )
    }

    // MARK: - Cancelling

    func test_closing_the_platform_page_stays_signed_out_and_completes_nothing() async throws {
        stubStart()
        hostedSignInPage.onOpenCalled = { _ in nil }

        try await sut.signInOnHostedPage()

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertNil(store.session)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.operationName), [Self.startOperation])
    }

    // MARK: - Failures

    func test_a_mismatched_state_throws_the_state_mismatch_and_stays_signed_out() async {
        stubStart()
        StubGraphQLProtocol.respond(
            to: Self.completeOperation,
            with: .graphQL(
                #"{"data":null,"errors":[{"message":"stale","extensions":{"code":"ERR_LOGIN_STATE_MISMATCH"}}]}"#
            )
        )
        shopperReturns(on: "\(Self.callback)?code=returned-code&state=stale-state")

        let error = await hostedSignInError()

        XCTAssertEqual(error?.type, .customer(.loginStateMismatch))
        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertNil(store.session)
    }

    func test_a_callback_without_a_code_throws_and_completes_nothing() async {
        stubStart()
        shopperReturns(on: "\(Self.callback)?error=access_denied&state=returned-state")

        let error = await hostedSignInError()

        XCTAssertEqual(error?.type, .generic)
        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.operationName), [Self.startOperation])
    }

    func test_a_hosted_sign_in_that_cannot_start_throws_and_opens_no_page() async {
        StubGraphQLProtocol.respond(
            to: Self.startOperation,
            with: .graphQL(#"{"data":null,"errors":[{"message":"no","extensions":{"code":"BAD_REQUEST"}}]}"#)
        )
        var openedPages: [URL] = []
        hostedSignInPage.onOpenCalled = { page in
            openedPages.append(page)
            return nil
        }

        let error = await hostedSignInError()

        XCTAssertEqual(error?.type, .generic)
        XCTAssertEqual(openedPages, [])
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_started_page_that_is_not_https_throws_and_opens_no_page() async {
        stubStart(page: "http://shop.example.com/authentication/login?state=issued-state")
        var openedPages: [URL] = []
        hostedSignInPage.onOpenCalled = { page in
            openedPages.append(page)
            return nil
        }

        let error = await hostedSignInError()

        XCTAssertEqual(error?.type, .generic)
        XCTAssertEqual(openedPages, [])
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_failing_completion_throws_the_failure_for_its_kind_and_stays_signed_out() async {
        stubStart()
        StubGraphQLProtocol.respond(to: Self.completeOperation, with: .failure(URLError(.timedOut)))
        shopperReturns(on: "\(Self.callback)?code=returned-code&state=returned-state")

        let error = await hostedSignInError()

        XCTAssertEqual(error?.type, .timeout)
        XCTAssertEqual(sut.state, .signedOut)
    }

    // MARK: - Helpers

    private func stubStart(page: String = platformPage) {
        StubGraphQLProtocol.respond(
            to: Self.startOperation,
            with: .graphQL(
                #"{"data":{"customerLoginStart":{"__typename":"CustomerLoginStart","url":"\#(page)"}}}"#
            )
        )
    }

    private func stubSuccessfulCompletion() {
        StubGraphQLProtocol.respond(
            to: Self.completeOperation,
            with: .graphQL(
                #"{"data":{"customerLoginComplete":{"__typename":"CustomerSessionToken","token":"customer-token","expiresAt":"2027-01-03T10:00:00.000Z"}}}"#
            )
        )
        StubGraphQLProtocol.respond(
            to: Self.meOperation,
            with: .graphQL(
                #"{"data":{"me":{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}}}"#
            )
        )
    }

    private func shopperReturns(on callback: String) {
        hostedSignInPage.onOpenCalled = { _ in URL(string: callback) }
    }

    private func hostedSignInError(
        file: StaticString = #filePath,
        line: UInt = #line
    ) async -> BFFRequestError? {
        do {
            try await sut.signInOnHostedPage()
            XCTFail("Expected a BFFRequestError", file: file, line: line)
            return nil
        } catch {
            return error as? BFFRequestError
        }
    }
}
