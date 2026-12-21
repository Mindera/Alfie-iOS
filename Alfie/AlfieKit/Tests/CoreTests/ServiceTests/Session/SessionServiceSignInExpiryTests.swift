import Combine
@testable import Core
import Foundation
import Mocks
import Model
import UIKit
import XCTest

final class SessionServiceSignInExpiryTests: XCTestCase {
    private static let apiKey = "api-key"
    private static let customerToken = "customer-token"
    private static let expiresAt = Date(timeIntervalSince1970: 1_800_000_000)
    private static let markerKey = "com.alfie.customer.session.marker"

    private var store: InMemoryCustomerSessionStore!
    private var userDefaults: MockUserDefaults!
    private var bffClient: BFFClientService!
    private var sut: SessionService!
    private var now: Date!
    private var expiryCount: Int!
    private var subscription: AnyCancellable?
    private let notificationCenter = NotificationCenter()

    override func setUpWithError() throws {
        try super.setUpWithError()
        now = Self.expiresAt.addingTimeInterval(-60)
        expiryCount = 0
        userDefaults = .storing()
        userDefaults.set(true, for: Self.markerKey)
        store = InMemoryCustomerSessionStore(
            session: .init(token: Self.customerToken, expiresAt: Self.expiresAt, displayName: "Casey")
        )
        try makeSUT()
    }

    override func tearDownWithError() throws {
        StubGraphQLProtocol.reset()
        subscription = nil
        sut = nil
        bffClient = nil
        store = nil
        userDefaults = nil
        now = nil
        expiryCount = nil
        try super.tearDownWithError()
    }

    // MARK: - The BFF ends the sign-in

    func test_a_401_with_each_expiry_code_on_a_customer_token_call_runs_sign_in_expiry() async throws {
        for code in ["UNAUTHENTICATED", "ERR_UNAUTHENTICATED", "ERR_SESSION_EXPIRED"] {
            StubGraphQLProtocol.reset()
            try store.save(.init(token: Self.customerToken, expiresAt: Self.expiresAt, displayName: "Casey"))
            try makeSUT()
            StubGraphQLProtocol.response = .graphQLFailure(code: code, status: 401)

            let error = await barcodeLookupError()

            XCTAssertEqual(error?.graphqlErrorCode, code, code)
            assertSignInExpiryRan(code)
        }
    }

    func test_the_call_that_met_the_expiry_is_not_replayed() async {
        StubGraphQLProtocol.response = .graphQLFailure(code: "ERR_SESSION_EXPIRED", status: 401)

        _ = await barcodeLookupError()

        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
    }

    func test_calls_after_the_expiry_send_the_api_key() async throws {
        StubGraphQLProtocol.response = .graphQLFailure(code: "ERR_SESSION_EXPIRED", status: 401)
        _ = await barcodeLookupError()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    func test_a_401_on_a_call_sent_with_the_api_key_announces_no_expiry() async throws {
        store.delete()
        try makeSUT()
        StubGraphQLProtocol.response = .graphQLFailure(code: "UNAUTHENTICATED", status: 401)

        _ = await barcodeLookupError()

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(expiryCount, 0)
    }

    func test_a_401_without_an_expiry_code_keeps_the_shopper_signed_in() async {
        StubGraphQLProtocol.response = .graphQLFailure(code: "ERR_FORBIDDEN", status: 401)

        _ = await barcodeLookupError()

        assertStillSignedIn()
    }

    // MARK: - Other failures

    func test_a_500_keeps_the_shopper_signed_in() async {
        StubGraphQLProtocol.response = .graphQLFailure(code: "ERR_INTERNAL_SERVER", status: 500)

        let error = await barcodeLookupError()

        XCTAssertEqual(error?.graphqlErrorStatus, 500)
        assertStillSignedIn()
    }

    func test_a_timeout_keeps_the_shopper_signed_in() async {
        StubGraphQLProtocol.response = .failure(URLError(.timedOut))

        let error = await barcodeLookupError()

        XCTAssertEqual(error?.type, .timeout)
        assertStillSignedIn()
    }

    func test_no_connection_keeps_the_shopper_signed_in() async {
        StubGraphQLProtocol.response = .failure(URLError(.notConnectedToInternet))

        _ = await barcodeLookupError()

        assertStillSignedIn()
    }

    // MARK: - Sign out

    func test_a_customer_logout_the_bff_answers_with_a_401_announces_no_expiry() async throws {
        StubGraphQLProtocol.response = .graphQLFailure(code: "ERR_SESSION_EXPIRED", status: 401)

        try await sut.signOut()

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(expiryCount, 0)
    }

    // MARK: - The sign-in passes its expiry date

    func test_a_call_after_the_expiry_date_runs_sign_in_expiry() async throws {
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        now = Self.expiresAt

        _ = try await bffClient.productByBarcode("123")

        assertSignInExpiryRan()
    }

    func test_a_call_after_the_expiry_date_is_sent_with_the_api_key() async throws {
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        now = Self.expiresAt

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    @MainActor
    func test_the_app_becoming_active_after_the_expiry_date_runs_sign_in_expiry() {
        now = Self.expiresAt

        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        assertSignInExpiryRan()
    }

    @MainActor
    func test_the_app_becoming_active_before_the_expiry_date_keeps_the_shopper_signed_in() {
        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        assertStillSignedIn()
    }

    func test_a_sign_in_already_past_its_expiry_date_at_launch_announces_no_expiry() async throws {
        now = Self.expiresAt
        try makeSUT()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(expiryCount, 0)
    }

    // MARK: - Helpers

    private func makeSUT() throws {
        let now: () -> Date = { [unowned self] in self.now }
        bffClient = try .overStubbedGraphQL(apiKey: Self.apiKey, customerSessionStore: store, now: now)
        sut = SessionService(
            bffClient: bffClient,
            store: store,
            userDefaults: userDefaults,
            isProtectedDataAvailable: { true },
            analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
            now: now,
            notificationCenter: notificationCenter
        )
        expiryCount = 0
        subscription = sut.signInExpiryPublisher.sink { [unowned self] in self.expiryCount += 1 }
    }

    private func barcodeLookupError() async -> BFFRequestError? {
        do {
            _ = try await bffClient.productByBarcode("123")
            XCTFail("Expected a BFFRequestError")
            return nil
        } catch {
            return error as? BFFRequestError
        }
    }

    private func assertSignInExpiryRan(_ message: String = "", file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(sut.state, .signedOut, message, file: file, line: line)
        XCTAssertNil(store.session, message, file: file, line: line)
        XCTAssertEqual(expiryCount, 1, message, file: file, line: line)
    }

    private func assertStillSignedIn(file: StaticString = #filePath, line: UInt = #line) {
        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"), file: file, line: line)
        XCTAssertEqual(store.session?.token, Self.customerToken, file: file, line: line)
        XCTAssertEqual(expiryCount, 0, file: file, line: line)
    }
}
