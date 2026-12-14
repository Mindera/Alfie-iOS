import AlicerceLogging
import Mocks
import Model
import TestUtils
import XCTest
@testable import AppFeature

/// The sign-out → discard-cart wiring, which lives in `AppFeatureViewModel` because it is app-graph
/// policy rather than anything a single screen owns. Held here so the two things it turns on — that
/// a sign-out reaches the cart, and that a cold launch does not — cannot be broken silently.
final class SignOutDiscardsCartTests: XCTestCase {
    private var sut: AppFeatureViewModel!
    private var cartService: MockCartService!
    private var sessionService: MockSessionService!
    private var spawnedWork: SpawnedWork!
    private var discardCount: Int!

    override func setUpWithError() throws {
        try super.setUpWithError()
        cartService = .init()
        sessionService = .init()
        spawnedWork = .init()
        discardCount = 0
        cartService.onDiscardCartCalled = { [unowned self] in self.discardCount += 1 }
    }

    override func tearDownWithError() throws {
        sut = nil
        cartService = nil
        sessionService = nil
        spawnedWork = nil
        discardCount = nil
        try super.tearDownWithError()
    }

    @MainActor
    func test_signing_out_discards_the_cart() async throws {
        makeSUT()
        sessionService.send(state: .signedIn(displayName: "Casey"))

        try await sessionService.signOut()
        await spawnedWork.run()

        XCTAssertEqual(discardCount, 1)
    }

    func test_sign_in_expiry_discards_the_cart() async {
        makeSUT()
        sessionService.send(state: .signedIn(displayName: "Casey"))

        sessionService.expireSignIn()
        await spawnedWork.run()

        XCTAssertEqual(discardCount, 1)
    }

    /// The Wishlist is kept on the device and needs no sign-in, so it is not the Customer's data
    /// and Sign out must not lose it (Mindera/Alfie-iOS#308).
    @MainActor
    func test_signing_out_leaves_the_wishlist_alone() async throws {
        let wishlistService = MockWishlistService(products: [SelectedProduct(product: .fixture(id: "saved"))])
        makeSUT(wishlistService: wishlistService)
        sessionService.send(state: .signedIn(displayName: "Casey"))

        try await sessionService.signOut()
        await spawnedWork.run()

        let wishlist = await wishlistService.getWishlistContent()
        XCTAssertEqual(wishlist.map(\.product.id), ["saved"])
    }

    /// The publisher replays its current value on subscribe, and that value is "signed out" on every
    /// cold launch. Without the `dropFirst` this test pins, the bag would be emptied before it was
    /// ever shown — a shopper who added something, killed the app and came back would find it gone.
    func test_launching_signed_out_leaves_the_cart_alone() async {
        makeSUT()
        await spawnedWork.run()

        XCTAssertEqual(discardCount, 0)
    }

    /// Signing in must not take the bag away either — a guest cart carries over into the session.
    func test_signing_in_leaves_the_cart_alone() async {
        makeSUT()

        sessionService.send(state: .signedIn(displayName: "Casey"))
        await spawnedWork.run()

        XCTAssertEqual(discardCount, 0)
    }

    // MARK: - Helpers

    private func makeSUT(wishlistService: MockWishlistService = .init()) {
        sut = AppFeatureViewModel(
            serviceProvider: MockServiceProvider(
                cartService: cartService,
                wishlistService: wishlistService,
                sessionService: sessionService
            ),
            log: Log.DummyLogger(),
            startupCompletionDelay: 0,
            spawn: spawnedWork.spawn
        )
    }
}
