import Combine
@testable import Core
import Foundation
import Mocks
import Model
import TestUtils
import UIKit
import XCTest

final class SessionServiceTests: XCTestCase {
    private static let apiKey = "api-key"
    private static let customerToken = "customer-token"
    private static let expiresAt = Date(timeIntervalSince1970: 1_800_000_000)
    private static let loginOperation = "CustomerLoginWithPasswordMutation"
    private static let meOperation = "MeQuery"
    private static let loginMethodOperation = "CustomerLoginMethodQuery"
    private static let logoutOperation = "CustomerLogoutMutation"

    private static let markerKey = "com.alfie.customer.session.marker"

    private var store: InMemoryCustomerSessionStore!
    private var userDefaults: MockUserDefaults!
    private var bffClient: BFFClientService!
    private var sut: SessionService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = InMemoryCustomerSessionStore()
        userDefaults = .storing()
        userDefaults.set(true, for: Self.markerKey)
        try makeSUT()
    }

    override func tearDownWithError() throws {
        StubGraphQLProtocol.reset()
        sut = nil
        bffClient = nil
        store = nil
        userDefaults = nil
        try super.tearDownWithError()
    }

    // MARK: - Password sign-in

    func test_sign_in_with_a_first_name_signs_in_as_that_first_name() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)

        try await sut.signIn(email: "casey@example.com", password: "secret")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
    }

    func test_sign_in_without_a_first_name_signs_in_as_the_email() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":null}"#)

        try await sut.signIn(email: "casey@example.com", password: "secret")

        XCTAssertEqual(sut.state, .signedIn(displayName: "casey@example.com"))
    }

    func test_sign_in_publishes_the_signed_in_state() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)
        var states: [CustomerSessionState] = []
        let subscription = sut.statePublisher.sink { states.append($0) }

        try await sut.signIn(email: "casey@example.com", password: "secret")

        XCTAssertEqual(states, [.signedOut, .signedIn(displayName: "Casey")])
        subscription.cancel()
    }

    func test_sign_in_sends_the_login_without_a_cart_id_then_me_in_its_own_operation() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)

        try await sut.signIn(email: "casey@example.com", password: "secret")

        let requests = StubGraphQLProtocol.sentRequests
        XCTAssertEqual(requests.map(\.operationName), [Self.loginOperation, Self.meOperation])
        XCTAssertEqual(requests.first?.body.contains("casey@example.com"), true)
        XCTAssertEqual(requests.first?.body.contains("cartId"), false)
    }

    // MARK: - Authorization

    func test_signed_out_calls_send_the_api_key() async throws {
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_signed_in_calls_send_the_customer_token_instead_of_the_api_key() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        try await sut.signIn(email: "casey@example.com", password: "secret")

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(
            StubGraphQLProtocol.sentRequests.map(\.authorization),
            ["Bearer api-key", "Bearer customer-token", "Bearer customer-token"]
        )
    }

    func test_calls_after_sign_out_send_the_api_key_again() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        try await sut.signIn(email: "casey@example.com", password: "secret")
        try await sut.signOut()

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    func test_sign_out_ends_the_session_at_the_bff_with_the_customer_token() async throws {
        try await signInAsCasey()
        stubLogout(.graphQL(#"{"data":{"customerLogout":true}}"#))

        try await sut.signOut()

        let logout = StubGraphQLProtocol.sentRequests.last
        XCTAssertEqual(logout?.operationName, Self.logoutOperation)
        XCTAssertEqual(logout?.authorization, "Bearer customer-token")
        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertNil(store.session)
    }

    func test_sign_out_signs_the_device_out_whatever_customer_logout_answers() async throws {
        let failures: [(name: String, response: StubGraphQLProtocol.Response)] = [
            ("no connection", .failure(URLError(.notConnectedToInternet))),
            ("timeout", .failure(URLError(.timedOut))),
            (
                "server error",
                .graphQL(
                    #"{"data":null,"errors":[{"message":"oops","extensions":{"code":"ERR_INTERNAL_SERVER"}}]}"#,
                    status: 500
                )
            ),
            (
                "session already ended",
                .graphQL(
                    #"{"data":null,"errors":[{"message":"gone","extensions":{"code":"ERR_SESSION_EXPIRED"}}]}"#,
                    status: 401
                )
            ),
            ("logout refused", .graphQL(#"{"data":{"customerLogout":false}}"#)),
        ]

        for (name, response) in failures {
            StubGraphQLProtocol.reset()
            try await signInAsCasey()
            stubLogout(response)

            try await sut.signOut()

            XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.operationName, Self.logoutOperation, name)
            XCTAssertEqual(sut.state, .signedOut, name)
            XCTAssertNil(store.session, name)
        }
    }

    func test_sign_out_signs_the_device_out_before_customer_logout_is_sent() async throws {
        try await signInAsCasey()
        stubLogout(.failure(URLError(.timedOut)))
        var requestsSentBeforeSignedOut: [String?]?
        let subscription = sut.statePublisher
            .filter { $0 == .signedOut }
            .sink { _ in requestsSentBeforeSignedOut = StubGraphQLProtocol.sentRequests.map(\.operationName) }

        try await sut.signOut()

        XCTAssertEqual(requestsSentBeforeSignedOut, [Self.loginOperation, Self.meOperation])
        subscription.cancel()
    }

    func test_a_sign_out_that_cannot_clear_the_store_keeps_the_session_at_the_bff() async throws {
        try makeSUTOverAStuckStore()

        try? await sut.signOut()

        XCTAssertEqual(StubGraphQLProtocol.requestCount, 0)
    }

    func test_sign_out_publishes_the_signed_out_state() async throws {
        try await signInAsCasey()
        stubLogout(.failure(URLError(.notConnectedToInternet)))
        var states: [CustomerSessionState] = []
        let subscription = sut.statePublisher.sink { states.append($0) }

        try await sut.signOut()

        XCTAssertEqual(states, [.signedIn(displayName: "Casey"), .signedOut])
        subscription.cancel()
    }

    func test_a_sign_out_that_cannot_clear_the_store_throws_and_stays_signed_in_on_the_customer_token() async throws {
        try makeSUTOverAStuckStore()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        do {
            try await sut.signOut()
            XCTFail("Expected the store's error")
        } catch {
            XCTAssertTrue(error is FaultyCustomerSessionStore.Failed)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer customer-token")
    }

    // MARK: - Relaunch

    func test_a_new_session_over_a_stored_sign_in_starts_signed_in_and_sends_the_customer_token() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        try await sut.signIn(email: "casey@example.com", password: "secret")

        try makeSUT()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer customer-token")
    }

    func test_a_new_session_over_a_stored_sign_in_before_its_expiry_starts_signed_in() throws {
        try store.save(.init(token: Self.customerToken, expiresAt: Self.expiresAt, displayName: "Casey"))

        try makeSUT(now: { Self.expiresAt.addingTimeInterval(-1) })

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
    }

    func test_a_new_session_over_a_stored_sign_in_at_its_expiry_starts_signed_out_and_never_sends_the_token() async throws {
        try store.save(.init(token: Self.customerToken, expiresAt: Self.expiresAt, displayName: "Casey"))
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUT(now: { Self.expiresAt })
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertNil(store.session)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_stored_sign_in_the_store_hands_over_late_is_adopted_when_the_app_becomes_active() throws {
        let lateStore = FaultyCustomerSessionStore(session: nil)
        let notificationCenter = NotificationCenter()
        try makeSUT(store: lateStore, notificationCenter: notificationCenter)
        var states: [CustomerSessionState] = []
        let subscription = sut.statePublisher.sink { states.append($0) }

        lateStore.stored = .init(token: Self.customerToken, expiresAt: .distantFuture, displayName: "Casey")
        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        XCTAssertEqual(states, [.signedOut, .signedIn(displayName: "Casey")])
        subscription.cancel()
    }

    func test_an_expired_sign_in_the_store_hands_over_late_is_deleted_not_adopted() throws {
        let lateStore = FaultyCustomerSessionStore(session: nil)
        let notificationCenter = NotificationCenter()
        try makeSUT(store: lateStore, now: { Self.expiresAt }, notificationCenter: notificationCenter)

        lateStore.stored = .init(token: Self.customerToken, expiresAt: Self.expiresAt, displayName: "Casey")
        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertNil(lateStore.session)
    }

    func test_an_expired_stored_sign_in_that_cannot_be_deleted_starts_signed_out_and_is_never_sent() async throws {
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverAStuckStore(expiresAt: Self.expiresAt, now: { Self.expiresAt })
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_sign_in_the_bff_ended_that_cannot_be_deleted_is_not_adopted_when_the_app_becomes_active() async throws {
        let notificationCenter = NotificationCenter()
        try await meetSignInExpiryOverAStuckStore(notificationCenter: notificationCenter)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_sign_in_the_bff_ended_that_cannot_be_deleted_is_never_sent_again() async throws {
        try await meetSignInExpiryOverAStuckStore()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    func test_a_new_session_with_nothing_stored_starts_signed_out() {
        XCTAssertEqual(sut.state, .signedOut)
    }

    // MARK: - Fresh install

    func test_a_stored_sign_in_on_a_fresh_install_starts_signed_out_and_sends_the_api_key() async throws {
        store.save(.init(token: Self.customerToken, expiresAt: .distantFuture, displayName: "Casey"))
        userDefaults.remove(for: Self.markerKey)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUT()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_first_launch_with_nothing_stored_starts_signed_out() throws {
        userDefaults.remove(for: Self.markerKey)

        try makeSUT()

        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_sign_in_stored_after_a_first_launch_with_nothing_stored_is_still_there_in_a_new_session() throws {
        userDefaults.remove(for: Self.markerKey)
        try makeSUT()
        store.save(.init(token: Self.customerToken, expiresAt: .distantFuture, displayName: "Casey"))

        try makeSUT()

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
    }

    func test_a_fresh_install_over_a_stored_sign_in_announces_no_sign_in_expiry() throws {
        store.save(.init(token: Self.customerToken, expiresAt: .distantFuture, displayName: "Casey"))
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        var expiryCount = 0

        try makeSUT(notificationCenter: notificationCenter)
        let subscription = sut.signInExpiryPublisher.sink { expiryCount += 1 }
        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        XCTAssertEqual(expiryCount, 0)
        subscription.cancel()
    }

    func test_a_fresh_install_over_a_stored_sign_in_that_cannot_be_deleted_announces_no_sign_in_expiry() throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        var expiryCount = 0

        try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        let subscription = sut.signInExpiryPublisher.sink { expiryCount += 1 }
        notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)

        XCTAssertEqual(expiryCount, 0)
        subscription.cancel()
    }

    func test_a_fresh_install_over_a_stored_sign_in_that_cannot_be_deleted_starts_signed_out_and_sends_the_api_key() async throws {
        userDefaults.remove(for: Self.markerKey)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverAStuckStore()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_fresh_install_over_a_stored_sign_in_that_cannot_be_deleted_leaves_the_marker_unwritten() throws {
        userDefaults.remove(for: Self.markerKey)

        try makeSUTOverAStuckStore()

        XCTAssertNil(userDefaults.forcedValueForKey[Self.markerKey])
    }

    func test_a_stored_sign_in_a_fresh_install_could_not_delete_is_deleted_when_the_app_becomes_active() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        let stuckStore = try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        stuckStore.failsDelete = false

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        XCTAssertNil(stuckStore.stored)
        XCTAssertEqual(userDefaults.forcedValueForKey[Self.markerKey] as? Bool, true)
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_stored_sign_in_deleted_when_the_app_became_active_is_not_there_in_a_new_session() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        let stuckStore = try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        stuckStore.failsDelete = false
        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUT(store: stuckStore)
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_stored_sign_in_a_fresh_install_could_not_delete_is_deleted_at_the_next_launch() async throws {
        userDefaults.remove(for: Self.markerKey)
        let stuckStore = try makeSUTOverAStuckStore()
        stuckStore.failsDelete = false
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUT(store: stuckStore)
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_the_session_after_a_stored_sign_in_was_deleted_at_the_next_launch_stays_signed_out() async throws {
        userDefaults.remove(for: Self.markerKey)
        let stuckStore = try makeSUTOverAStuckStore()
        stuckStore.failsDelete = false
        try makeSUT(store: stuckStore)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUT(store: stuckStore)
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_failed_sign_in_save_does_not_make_the_older_stored_sign_in_adoptable_when_the_app_becomes_active() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        let stuckStore = try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        stuckStore.failsSave = true
        try? await signInAsCasey()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    func test_a_stored_sign_in_a_fresh_install_still_cannot_delete_stays_signed_out_when_the_app_becomes_active() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_stored_sign_in_that_could_not_be_deleted_is_adopted_once_it_proves_to_be_of_this_install() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        userDefaults.set(true, for: Self.markerKey)
        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
    }

    func test_a_sign_in_while_an_older_stored_sign_in_awaits_deletion_stays_signed_in_when_the_app_becomes_active() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        let stuckStore = try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        stuckStore.failsDelete = false
        try await signInAsCasey()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer customer-token")
    }

    func test_a_sign_in_saved_just_before_the_app_becomes_active_is_not_deleted_as_the_older_stored_sign_in() async throws {
        userDefaults.remove(for: Self.markerKey)
        let notificationCenter = NotificationCenter()
        let stuckStore = try makeSUTOverAStuckStore(notificationCenter: notificationCenter)
        stuckStore.failsDelete = false
        let becameActive = expectation(description: "The app became active")
        stuckStore.onSave = {
            DispatchQueue.main.async {
                notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
                becameActive.fulfill()
            }
        }
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try await signInAsCasey()
        await fulfillment(of: [becameActive], timeout: .default)
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer customer-token")
    }

    // MARK: - Launch before first unlock

    /// Before first unlock UserDefaults reads as empty, so a missing marker proves nothing (#313, story 10).
    func test_a_launch_before_first_unlock_deletes_nothing_and_leaves_the_marker_unwritten() throws {
        let lockedStore = try makeSUTBeforeFirstUnlock()

        XCTAssertEqual(lockedStore.stored?.token, Self.customerToken)
        XCTAssertNil(userDefaults.forcedValueForKey[Self.markerKey])
    }

    func test_a_launch_before_first_unlock_starts_signed_out_and_sends_the_api_key() async throws {
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        _ = try makeSUTBeforeFirstUnlock()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_sign_in_of_this_install_is_kept_when_the_app_becomes_active_after_a_launch_before_first_unlock() async throws {
        let notificationCenter = NotificationCenter()
        let lockedStore = try makeSUTBeforeFirstUnlock(notificationCenter: notificationCenter)
        userDefaults.set(true, for: Self.markerKey)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(lockedStore.stored?.token, Self.customerToken)
        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
    }

    func test_a_sign_in_of_another_install_is_deleted_when_the_app_becomes_active_after_a_launch_before_first_unlock() async throws {
        let notificationCenter = NotificationCenter()
        let lockedStore = try makeSUTBeforeFirstUnlock(notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertNil(lockedStore.stored)
        XCTAssertEqual(userDefaults.forcedValueForKey[Self.markerKey] as? Bool, true)
        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_becoming_active_while_still_before_first_unlock_deletes_nothing_and_leaves_the_marker_unwritten() async throws {
        let notificationCenter = NotificationCenter()
        let lockedStore = try makeSUTBeforeFirstUnlock(notificationCenter: notificationCenter, unlocksAfterLaunch: false)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        XCTAssertEqual(lockedStore.stored?.token, Self.customerToken)
        XCTAssertNil(userDefaults.forcedValueForKey[Self.markerKey])
        XCTAssertEqual(sut.state, .signedOut)
    }

    // MARK: - Sign-in failures

    func test_invalid_credentials_throw_invalid_credentials_and_stay_signed_out() async {
        StubGraphQLProtocol.respond(
            to: Self.loginOperation,
            with: .graphQL(#"{"data":null,"errors":[{"message":"wrong","extensions":{"code":"ERR_INVALID_CREDENTIALS"}}]}"#)
        )

        let error = await signInError()

        XCTAssertEqual(error?.type, .customer(.invalidCredentials))
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_rate_limited_sign_in_throws_rate_limited_and_stays_signed_out() async {
        StubGraphQLProtocol.respond(
            to: Self.loginOperation,
            with: .graphQL(
                #"{"data":null,"errors":[{"message":"slow","extensions":{"code":"ERR_RATE_LIMITED"}}]}"#,
                status: 429
            )
        )

        let error = await signInError()

        XCTAssertEqual(error?.type, .rateLimited(retryAfter: nil))
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_any_other_sign_in_error_code_throws_generic_and_stays_signed_out() async {
        StubGraphQLProtocol.respond(
            to: Self.loginOperation,
            with: .graphQL(#"{"data":null,"errors":[{"message":"oops","extensions":{"code":"ERR_INTERNAL_SERVER"}}]}"#)
        )

        let error = await signInError()

        XCTAssertEqual(error?.type, .generic)
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_failed_sign_in_keeps_sending_the_api_key() async throws {
        StubGraphQLProtocol.respond(
            to: Self.loginOperation,
            with: .graphQL(#"{"data":null,"errors":[{"message":"wrong","extensions":{"code":"ERR_INVALID_CREDENTIALS"}}]}"#)
        )
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        _ = await signInError()

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    /// Without a display name there is no signed-in state to show, so a sign-in whose `me` fails
    /// counts as failed: the Shopper stays signed out and the token is not kept.
    func test_a_failing_me_after_login_throws_and_stays_signed_out_on_the_api_key() async throws {
        stubSuccessfulLogin()
        StubGraphQLProtocol.respond(to: Self.meOperation, with: .failure(URLError(.timedOut)))
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        let error = await signInError()

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(error?.type, .timeout)
        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    // MARK: - Sign-in method

    func test_sign_in_method_maps_password_and_hosted() async throws {
        let cases: [(raw: String, expected: SignInMethod)] = [("PASSWORD", .password), ("HOSTED", .hosted)]

        for (raw, expected) in cases {
            StubGraphQLProtocol.respond(
                to: Self.loginMethodOperation,
                with: .graphQL(#"{"data":{"customerLoginMethod":"\#(raw)"}}"#)
            )

            let method = try await sut.signInMethod()

            XCTAssertEqual(method, expected, "customerLoginMethod \(raw)")
        }
    }

    func test_sign_in_method_asks_the_bff_every_time() async throws {
        StubGraphQLProtocol.respond(
            to: Self.loginMethodOperation,
            with: .graphQL(#"{"data":{"customerLoginMethod":"PASSWORD"}}"#)
        )
        _ = try await sut.signInMethod()

        _ = try await sut.signInMethod()

        XCTAssertEqual(
            StubGraphQLProtocol.sentRequests.map(\.operationName),
            [Self.loginMethodOperation, Self.loginMethodOperation]
        )
    }

    func test_a_failing_sign_in_method_throws() async {
        StubGraphQLProtocol.respond(to: Self.loginMethodOperation, with: .failure(URLError(.timedOut)))

        do {
            _ = try await sut.signInMethod()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.type, .timeout)
        } catch {
            XCTFail("Unexpected error: \(error)")
        }
    }

    func test_a_sign_in_that_cannot_be_stored_throws_and_stays_signed_out_on_the_api_key() async throws {
        let failingStore = FaultyCustomerSessionStore(session: nil)
        failingStore.failsSave = true
        try makeSUT(store: failingStore)
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        do {
            try await sut.signIn(email: "casey@example.com", password: "secret")
            XCTFail("Expected the store's error")
        } catch {
            XCTAssertTrue(error is FaultyCustomerSessionStore.Failed)
        }
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    // MARK: - Helpers

    private func makeSUT(
        store: CustomerSessionStoreProtocol? = nil,
        now: @escaping () -> Date = { .distantPast },
        notificationCenter: NotificationCenter = .init(),
        isProtectedDataAvailable: @escaping () -> Bool = { true }
    ) throws {
        let store = store ?? self.store!
        bffClient = try .overStubbedGraphQL(apiKey: Self.apiKey, customerSessionStore: store, now: now)
        sut = SessionService(
            bffClient: bffClient,
            store: store,
            userDefaults: userDefaults,
            isProtectedDataAvailable: isProtectedDataAvailable,
            analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
            now: now,
            notificationCenter: notificationCenter
        )
    }

    private func stubSuccessfulLogin() {
        StubGraphQLProtocol.respond(
            to: Self.loginOperation,
            with: .graphQL(
                #"{"data":{"customerLoginWithPassword":{"__typename":"CustomerSessionToken","token":"\#(Self.customerToken)","expiresAt":"2027-01-03T10:00:00.000Z"}}}"#
            )
        )
    }

    @discardableResult
    private func makeSUTOverAStuckStore(
        expiresAt: Date = .distantFuture,
        now: @escaping () -> Date = { .distantPast },
        notificationCenter: NotificationCenter = .init()
    ) throws -> FaultyCustomerSessionStore {
        let stuckStore = FaultyCustomerSessionStore(
            session: .init(token: Self.customerToken, expiresAt: expiresAt, displayName: "Casey")
        )
        stuckStore.failsDelete = true
        try makeSUT(store: stuckStore, now: now, notificationCenter: notificationCenter)
        return stuckStore
    }

    private func makeSUTBeforeFirstUnlock(
        notificationCenter: NotificationCenter = .init(),
        unlocksAfterLaunch: Bool = true
    ) throws -> FaultyCustomerSessionStore {
        let lockedStore = FaultyCustomerSessionStore(
            session: .init(token: Self.customerToken, expiresAt: .distantFuture, displayName: "Casey")
        )
        userDefaults.remove(for: Self.markerKey)
        var isUnlocked = false
        try makeSUT(store: lockedStore, notificationCenter: notificationCenter, isProtectedDataAvailable: { isUnlocked })
        isUnlocked = unlocksAfterLaunch
        return lockedStore
    }

    private func meetSignInExpiryOverAStuckStore(notificationCenter: NotificationCenter = .init()) async throws {
        let stuckStore = FaultyCustomerSessionStore(
            session: .init(token: Self.customerToken, expiresAt: .distantFuture, displayName: "Casey")
        )
        stuckStore.failsDelete = true
        try makeSUT(store: stuckStore, notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQLFailure(code: "ERR_SESSION_EXPIRED", status: 401)
        _ = try? await bffClient.productByBarcode("123")
    }

    private func stubLogout(_ response: StubGraphQLProtocol.Response) {
        StubGraphQLProtocol.respond(to: Self.logoutOperation, with: response)
    }

    private func signInAsCasey() async throws {
        stubSuccessfulLogin()
        stubMe(#"{"__typename":"OmniCustomer","email":"casey@example.com","firstName":"Casey"}"#)
        try await sut.signIn(email: "casey@example.com", password: "secret")
    }

    private func stubMe(_ customer: String) {
        StubGraphQLProtocol.respond(to: Self.meOperation, with: .graphQL(#"{"data":{"me":\#(customer)}}"#))
    }

    private func signInError() async -> BFFRequestError? {
        do {
            try await sut.signIn(email: "casey@example.com", password: "secret")
            XCTFail("Expected a BFFRequestError")
            return nil
        } catch {
            return error as? BFFRequestError
        }
    }
}

private final class FaultyCustomerSessionStore: CustomerSessionStoreProtocol {
    struct Failed: Error {}

    var stored: StoredCustomerSession?
    var failsSave = false
    var failsDelete = false
    var onSave: (() -> Void)?

    init(session: StoredCustomerSession?) {
        self.stored = session
    }

    private var isForgotten = false

    var session: StoredCustomerSession? { isForgotten ? nil : stored }

    func save(_ session: StoredCustomerSession) throws {
        if failsSave { throw Failed() }
        stored = session
        isForgotten = false
        onSave?()
    }

    func delete() throws {
        if failsDelete { throw Failed() }
        stored = nil
    }

    func forgetEvenIfDeleteFails() {
        try? delete()
        isForgotten = true
    }

    func forgetWithoutDeleting() {
        isForgotten = true
    }

    func recallForgotten() {
        isForgotten = false
    }
}
