import Combine
@testable import Core
import Foundation
import Mocks
import Model
import Security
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

    private static let thisInstall = "11111111-1111-1111-1111-111111111111"
    private static let anotherInstall = "22222222-2222-2222-2222-222222222222"

    private var store: InMemoryCustomerSessionStore!
    private var keychain: MockKeychain!
    private var installIdFile: MockInstallIdentityFile!
    private var bffClient: BFFClientService!
    private var sut: SessionService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        store = InMemoryCustomerSessionStore()
        keychain = .storing()
        installIdFile = .storing(Self.thisInstall)
        try makeSUT()
    }

    override func tearDownWithError() throws {
        StubGraphQLProtocol.reset()
        sut = nil
        bffClient = nil
        store = nil
        keychain = nil
        installIdFile = nil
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

    /// iOS keeps Keychain items when an app is deleted; the install id goes with the app (#313).
    func test_a_stored_sign_in_of_a_deleted_install_starts_signed_out_and_sends_the_api_key() async throws {
        keychain.item = Self.keychainItem(installId: Self.anotherInstall)
        installIdFile.contents = nil
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverTheKeychain()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
        XCTAssertNil(keychain.item)
    }

    func test_a_stored_sign_in_of_this_install_starts_signed_in_and_sends_the_customer_token() async throws {
        keychain.item = Self.keychainItem(installId: Self.thisInstall)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverTheKeychain()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
    }

    func test_a_sign_in_on_a_fresh_install_is_still_there_in_a_new_session() async throws {
        installIdFile.contents = nil
        try makeSUTOverTheKeychain()
        try await signInAsCasey()

        try makeSUTOverTheKeychain()

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
    }

    func test_a_stored_sign_in_from_before_the_install_id_starts_signed_out_and_sends_the_api_key() async throws {
        keychain.item = Data(#"{"token":"customer-token","expiresAt":64092211200,"displayName":"Casey"}"#.utf8)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverTheKeychain()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
        XCTAssertNil(keychain.item)
    }

    func test_a_fresh_install_over_a_stored_sign_in_announces_no_sign_in_expiry_and_ends_no_session_at_the_bff() async throws {
        keychain.item = Self.keychainItem(installId: Self.anotherInstall)
        let notificationCenter = NotificationCenter()
        var expiryCount = 0
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        try makeSUTOverTheKeychain(notificationCenter: notificationCenter)
        let subscription = sut.signInExpiryPublisher.sink { expiryCount += 1 }
        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(expiryCount, 0)
        XCTAssertEqual(StubGraphQLProtocol.requestCount, 1)
        subscription.cancel()
    }

    func test_a_stored_sign_in_of_another_install_that_cannot_be_deleted_starts_signed_out_and_sends_the_api_key() async throws {
        keychain.item = Self.keychainItem(installId: Self.anotherInstall)
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverTheKeychain()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
    }

    func test_a_stored_sign_in_of_another_install_that_could_not_be_deleted_is_deleted_when_the_app_becomes_active() async throws {
        let notificationCenter = NotificationCenter()
        try makeSUTOverAnUndeletableSignInOfAnotherInstall(notificationCenter: notificationCenter)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        XCTAssertNil(keychain.item)
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_stored_sign_in_of_another_install_that_could_not_be_deleted_is_deleted_when_protected_data_becomes_available() async throws {
        let notificationCenter = NotificationCenter()
        try makeSUTOverAnUndeletableSignInOfAnotherInstall(notificationCenter: notificationCenter)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
        }

        XCTAssertNil(keychain.item)
        XCTAssertEqual(sut.state, .signedOut)
    }

    func test_a_sign_in_over_one_of_another_install_that_cannot_be_deleted_stays_signed_in_when_the_app_becomes_active() async throws {
        let notificationCenter = NotificationCenter()
        try makeSUTOverAnUndeletableSignInOfAnotherInstall(notificationCenter: notificationCenter)
        try await signInAsCasey()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer customer-token")
    }

    func test_a_failed_sign_in_save_does_not_make_the_sign_in_of_another_install_adoptable_when_the_app_becomes_active() async throws {
        let notificationCenter = NotificationCenter()
        keychain.item = Self.keychainItem(installId: Self.anotherInstall)
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }
        keychain.onUpdateCalled = { _, _ in errSecInteractionNotAllowed }
        try makeSUTOverTheKeychain(notificationCenter: notificationCenter)
        try? await signInAsCasey()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.last?.authorization, "Bearer api-key")
    }

    /// The old endpoint's customer token is never sent to the new one, even when the install id
    /// file could not be removed (#313, stories 12 and 13).
    func test_a_stored_sign_in_is_kept_but_not_used_after_an_install_identity_reset_that_failed() async throws {
        keychain.item = Self.keychainItem(installId: Self.thisInstall)
        installIdFile.onRemoveCalled = { throw CocoaError(.fileWriteNoPermission) }
        let installIdentity = InstallIdentity(file: installIdFile, log: MockLogger())
        try? installIdentity.reset()
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        try makeSUTOverTheKeychain(installIdentity: installIdentity)

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
        XCTAssertEqual(keychain.item, Self.keychainItem(installId: Self.thisInstall))
    }

    // MARK: - Launch on a locked device

    /// A launch before first unlock cannot read the Keychain: that is no fresh install (#313, story 10).
    func test_a_launch_that_cannot_read_the_keychain_starts_signed_out_sends_the_api_key_and_deletes_nothing() async throws {
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverAKeychainThatCannotBeRead()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
        XCTAssertEqual(keychain.item, Self.keychainItem(installId: Self.thisInstall))
    }

    func test_a_sign_in_the_keychain_could_not_hand_over_at_launch_is_adopted_when_protected_data_becomes_available() async throws {
        let notificationCenter = NotificationCenter()
        let unlock = try makeSUTOverAKeychainThatCannotBeRead(notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        unlock()
        await MainActor.run {
            notificationCenter.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
        }

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
    }

    func test_a_sign_in_the_keychain_still_cannot_hand_over_stays_signed_out_and_undeleted_when_the_app_becomes_active() async throws {
        let notificationCenter = NotificationCenter()
        try makeSUTOverAKeychainThatCannotBeRead(notificationCenter: notificationCenter)

        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(keychain.item, Self.keychainItem(installId: Self.thisInstall))
    }

    /// A locked device can report an item that is there as not found.
    func test_a_sign_in_the_keychain_reported_as_not_found_at_launch_is_adopted_when_the_app_becomes_active() async throws {
        let notificationCenter = NotificationCenter()
        let unlock = try makeSUTOverAKeychainThatCannotBeRead(status: errSecItemNotFound, notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        unlock()
        await MainActor.run {
            notificationCenter.post(name: UIApplication.didBecomeActiveNotification, object: nil)
        }

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
    }

    func test_a_launch_that_cannot_read_the_install_id_starts_signed_out_sends_the_api_key_and_deletes_and_mints_nothing() async throws {
        var mintCount = 0
        installIdFile.onWriteCalled = { _ in mintCount += 1 }
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)

        try makeSUTOverAnInstallIdThatCannotBeRead()
        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedOut)
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer api-key"])
        XCTAssertEqual(keychain.item, Self.keychainItem(installId: Self.thisInstall))
        XCTAssertEqual(mintCount, 0)
    }

    func test_a_sign_in_is_adopted_when_protected_data_becomes_available_after_a_launch_that_could_not_read_the_install_id() async throws {
        let notificationCenter = NotificationCenter()
        let unlock = try makeSUTOverAnInstallIdThatCannotBeRead(notificationCenter: notificationCenter)
        StubGraphQLProtocol.response = .graphQL(#"{"data":{"productByBarcode":null}}"#)
        unlock()
        await MainActor.run {
            notificationCenter.post(name: UIApplication.protectedDataDidBecomeAvailableNotification, object: nil)
        }

        _ = try await bffClient.productByBarcode("123")

        XCTAssertEqual(sut.state, .signedIn(displayName: "Casey"))
        XCTAssertEqual(StubGraphQLProtocol.sentRequests.map(\.authorization), ["Bearer customer-token"])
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
        notificationCenter: NotificationCenter = .init()
    ) throws {
        let store = store ?? self.store!
        bffClient = try .overStubbedGraphQL(apiKey: Self.apiKey, customerSessionStore: store, now: now)
        sut = SessionService(
            bffClient: bffClient,
            store: store,
            hostedSignInPage: MockHostedSignInPage(),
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

    private func makeSUTOverAStuckStore(
        expiresAt: Date = .distantFuture,
        now: @escaping () -> Date = { .distantPast }
    ) throws {
        let stuckStore = FaultyCustomerSessionStore(
            session: .init(token: Self.customerToken, expiresAt: expiresAt, displayName: "Casey")
        )
        stuckStore.failsDelete = true
        try makeSUT(store: stuckStore, now: now)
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

    private func makeSUTOverTheKeychain(
        installIdentity: InstallIdentityProtocol? = nil,
        notificationCenter: NotificationCenter = .init()
    ) throws {
        let keychainStore = KeychainCustomerSessionStore(
            keychain: keychain,
            installIdentity: installIdentity ?? InstallIdentity(file: installIdFile, log: MockLogger()),
            log: MockLogger()
        )
        try makeSUT(store: keychainStore, notificationCenter: notificationCenter)
    }

    private func makeSUTOverAnUndeletableSignInOfAnotherInstall(notificationCenter: NotificationCenter) throws {
        keychain.item = Self.keychainItem(installId: Self.anotherInstall)
        let deleting = keychain.onDeleteCalled
        keychain.onDeleteCalled = { _ in errSecInteractionNotAllowed }
        try makeSUTOverTheKeychain(notificationCenter: notificationCenter)
        keychain.onDeleteCalled = deleting
    }

    /// Returns the unlock: after it the Keychain hands over the sign-in of this install.
    @discardableResult
    private func makeSUTOverAKeychainThatCannotBeRead(
        status: OSStatus = errSecInteractionNotAllowed,
        notificationCenter: NotificationCenter = .init()
    ) throws -> () -> Void {
        keychain.item = Self.keychainItem(installId: Self.thisInstall)
        let reading = keychain.onCopyMatchingCalled
        keychain.onCopyMatchingCalled = { _ in (status, nil) }
        try makeSUTOverTheKeychain(notificationCenter: notificationCenter)
        return { [keychain] in keychain?.onCopyMatchingCalled = reading }
    }

    /// Returns the unlock: after it the install id file can be read.
    @discardableResult
    private func makeSUTOverAnInstallIdThatCannotBeRead(notificationCenter: NotificationCenter = .init()) throws -> () -> Void {
        keychain.item = Self.keychainItem(installId: Self.thisInstall)
        let reading = installIdFile.onReadCalled
        installIdFile.onReadCalled = { throw CocoaError(.fileReadNoPermission) }
        try makeSUTOverTheKeychain(notificationCenter: notificationCenter)
        return { [installIdFile] in installIdFile?.onReadCalled = reading }
    }

    private static func keychainItem(installId: String) -> Data {
        Data(
            #"{"session":{"token":"customer-token","expiresAt":64092211200,"displayName":"Casey"},"installId":"\#(installId)"}"#
                .utf8
        )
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

    init(session: StoredCustomerSession?) {
        self.stored = session
    }

    private var isForgotten = false

    var session: StoredCustomerSession? { isForgotten ? nil : stored }

    func save(_ session: StoredCustomerSession) throws {
        if failsSave { throw Failed() }
        stored = session
    }

    func delete() throws {
        if failsDelete { throw Failed() }
        stored = nil
    }

    func forgetEvenIfDeleteFails() {
        try? delete()
        isForgotten = true
    }
}
