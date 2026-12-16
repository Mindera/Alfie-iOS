import AlicerceLogging
@testable import AppFeature
@testable import Bag
import Combine
import Core
import Mocks
import Model
import TestSeed
import XCTest

/// Journeys 5 and 6 of the customer sign-in spec (Mindera/Alfie-Home#6, Testing Decisions).
final class SignInExpiryIntegrationTests: CustomerSessionIntegrationTestCase {
    private static let cartReadFaultPath = "mock/faults/cart-read"
    private static let cartStorageKey = "cart"
    private static let timeout: TimeInterval = 10

    // MARK: - Journey 5

    /// Sign-in reads `me` before the device counts as signed in, so the expired Customer's dead
    /// token ends the sign-in attempt and never reaches the token store.
    func test_sign_in_as_the_expired_customer_fails_on_me_and_stays_signed_out() async throws {
        do {
            try await session.signIn(
                email: SeedAnchors.Customers.Expired.email,
                password: SeedAnchors.Customers.password
            )
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_SESSION_EXPIRED")
            XCTAssertEqual(error.graphqlErrorStatus, 401)
        }

        XCTAssertEqual(session.state, .signedOut)
        XCTAssertNil(customerSessionStore.session)
    }

    func test_the_first_me_of_a_device_signed_in_as_the_expired_customer_runs_sign_in_expiry() async throws {
        try await launchSignedInAsTheExpiredCustomer()

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_SESSION_EXPIRED")
        }

        XCTAssertEqual(session.state, .signedOut)
        XCTAssertNil(customerSessionStore.session)
        XCTAssertEqual(signInExpiryCount, 1)
    }

    func test_calls_after_sign_in_expiry_are_sent_signed_out() async throws {
        try await launchSignedInAsTheExpiredCustomer()
        _ = try? await sut.me()

        do {
            _ = try await sut.me()
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorCode, "ERR_UNAUTHENTICATED")
        }

        XCTAssertEqual(signInExpiryCount, 1)
    }

    @MainActor
    func test_sign_in_expiry_empties_the_bag_and_shows_the_expiry_message() async throws {
        let cartService = CartService(
            bffClient: sut,
            userDefaults: MockUserDefaults.storing(),
            storageKey: Self.cartStorageKey
        )
        try await cartService.add(line: try await twoAddableVariants().0)
        try await launchSignedInAsTheExpiredCustomer()
        let app = AppFeatureViewModel(
            serviceProvider: MockServiceProvider(cartService: cartService, sessionService: session),
            log: Log.DummyLogger(),
            startupCompletionDelay: 0
        )
        let bagEmptied = expectation(description: "The Bag empties")
        let subscription = cartService.cartPublisher
            .first { $0 == nil }
            .sink { _ in bagEmptied.fulfill() }

        _ = try? await sut.me()
        await fulfillment(of: [bagEmptied], timeout: Self.timeout)

        subscription.cancel()
        XCTAssertTrue(app.rootTabViewModel.isSignInExpiryMessageShown)
    }

    // MARK: - Journey 6

    func test_a_bag_read_failing_with_500_keeps_the_shopper_signed_in() async throws {
        let cartService = try await signInWithACartAndSwitchTheCartReadFaultOn()

        do {
            _ = try await sut.getCart(cartId: XCTUnwrap(cartService.cart?.id))
            XCTFail("Expected a BFFRequestError")
        } catch let error as BFFRequestError {
            XCTAssertEqual(error.graphqlErrorStatus, 500)
        }

        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Default.firstName))
        XCTAssertEqual(signInExpiryCount, 0)
        XCTAssertNotNil(customerSessionStore.session)
    }

    @MainActor
    func test_a_bag_read_failing_with_500_shows_the_bag_its_failure() async throws {
        let userDefaults = MockUserDefaults.storing()
        _ = try await signInWithACartAndSwitchTheCartReadFaultOn(userDefaults: userDefaults)
        let bag = BagViewModel(
            dependencies: BagDependencyContainer(
                cartService: CartService(bffClient: sut, userDefaults: userDefaults, storageKey: Self.cartStorageKey),
                analytics: MockAnalyticsTracker().eraseToAnyAnalyticsTracker(),
                log: Log.DummyLogger()
            ),
            navigate: { _ in }
        )
        let failureShown = expectation(description: "The Bag shows its failure")
        var failure: BFFRequestError?
        let subscription = bag.$state
            .compactMap { state -> BFFRequestError? in
                guard case .error(let error) = state else { return nil }
                return error
            }
            .first()
            .sink {
                failure = $0
                failureShown.fulfill()
            }

        bag.viewDidAppear()
        await fulfillment(of: [failureShown], timeout: Self.timeout)

        subscription.cancel()
        XCTAssertEqual(failure?.graphqlErrorStatus, 500)
        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Default.firstName))
    }

    // MARK: - Helpers

    private func signInWithACartAndSwitchTheCartReadFaultOn(
        userDefaults: UserDefaultsProtocol = MockUserDefaults.storing()
    ) async throws -> CartService {
        try await session.signIn(
            email: SeedAnchors.Customers.Default.email,
            password: SeedAnchors.Customers.password
        )
        let cartService = CartService(bffClient: sut, userDefaults: userDefaults, storageKey: Self.cartStorageKey)
        try await cartService.add(line: try await twoAddableVariants().0)
        addTeardownBlock { try await self.switchCartReadFault(on: false) }
        try await switchCartReadFault(on: true)
        return cartService
    }

    /// The device as a launch finds it when the BFF ended the sign-in while the app was closed:
    /// the token is stored and unexpired by its date, but the BFF no longer honours it.
    private func launchSignedInAsTheExpiredCustomer() async throws {
        let token = try await sut.customerLoginWithPassword(
            email: SeedAnchors.Customers.Expired.email,
            password: SeedAnchors.Customers.password
        )
        customerSessionStore.save(
            StoredCustomerSession(
                token: token.token,
                expiresAt: token.expiresAt,
                displayName: SeedAnchors.Customers.Expired.firstName
            )
        )
        launchSession()
        XCTAssertEqual(session.state, .signedIn(displayName: SeedAnchors.Customers.Expired.firstName))
    }

    private func switchCartReadFault(on isOn: Bool) async throws {
        var request = graphQLRequest(timeout: 15)
        request.url = baseURL.appending(path: Self.cartReadFaultPath)
        request.httpMethod = isOn ? "PUT" : "DELETE"

        let (_, response) = try await URLSession.shared.data(for: request)

        XCTAssertEqual((response as? HTTPURLResponse)?.statusCode, 204)
    }
}
