import AlicerceLogging
import Mocks
import Model
import TestUtils
import XCTest
@testable import AppFeature

final class SignInExpiryMessageTests: XCTestCase {
    private var sut: AppFeatureViewModel!
    private var cartService: MockCartService!
    private var sessionService: MockSessionService!
    private var spawnedWork: SpawnedWork!

    override func setUpWithError() throws {
        try super.setUpWithError()
        cartService = .init()
        sessionService = .init(state: .signedIn(displayName: "Casey"))
        spawnedWork = .init()
        sut = AppFeatureViewModel(
            serviceProvider: MockServiceProvider(cartService: cartService, sessionService: sessionService),
            log: Log.DummyLogger(),
            startupCompletionDelay: 0,
            spawn: spawnedWork.spawn
        )
    }

    override func tearDownWithError() throws {
        sut = nil
        cartService = nil
        sessionService = nil
        spawnedWork = nil
        try super.tearDownWithError()
    }

    func test_sign_in_expiry_shows_the_expiry_message() {
        sessionService.expireSignIn()

        XCTAssertTrue(sut.rootTabViewModel.hasSignInExpired)
    }

    func test_sign_in_expiry_never_opens_sign_in_by_itself() {
        sessionService.expireSignIn()

        XCTAssertNil(sut.rootTabViewModel.signInCover)
    }

    func test_sign_in_expiry_empties_the_bag() async {
        var discardCount = 0
        cartService.onDiscardCartCalled = { discardCount += 1 }

        sessionService.expireSignIn()
        await spawnedWork.run()

        XCTAssertEqual(discardCount, 1)
    }

    func test_the_sign_in_action_opens_sign_in_and_takes_the_message_away() {
        sessionService.expireSignIn()

        sut.rootTabViewModel.didTapSignInAfterExpiry()

        XCTAssertNotNil(sut.rootTabViewModel.signInCover)
        XCTAssertFalse(sut.rootTabViewModel.hasSignInExpired)
    }

    func test_signing_in_again_takes_the_message_away() {
        sessionService.expireSignIn()

        sessionService.send(state: .signedIn(displayName: "Casey"))

        XCTAssertFalse(sut.rootTabViewModel.hasSignInExpired)
    }

    @MainActor
    func test_signing_out_shows_no_expiry_message() async throws {
        try await sessionService.signOut()

        XCTAssertFalse(sut.rootTabViewModel.hasSignInExpired)
    }
}
