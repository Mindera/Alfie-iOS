import AlicerceLogging
import Mocks
import Model
import TestUtils
import XCTest
@testable import AppFeature

final class SignInExpiryMessageTests: XCTestCase {
    private var sut: AppFeatureViewModel!
    private var sessionService: MockSessionService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        sessionService = .init(state: .signedIn(displayName: "Casey"))
        sut = AppFeatureViewModel(
            serviceProvider: MockServiceProvider(sessionService: sessionService),
            log: Log.DummyLogger(),
            startupCompletionDelay: 0
        )
    }

    override func tearDownWithError() throws {
        sut = nil
        sessionService = nil
        try super.tearDownWithError()
    }

    func test_sign_in_expiry_shows_the_expiry_message() {
        sessionService.expireSignIn()

        XCTAssertTrue(sut.rootTabViewModel.isSignInExpiryMessageShown)
    }

    func test_sign_in_expiry_never_opens_sign_in_by_itself() {
        sessionService.expireSignIn()

        XCTAssertNil(sut.rootTabViewModel.signInCover)
    }

    func test_the_sign_in_action_opens_sign_in_and_takes_the_message_away() {
        sessionService.expireSignIn()

        sut.rootTabViewModel.didTapSignInAfterExpiry()

        XCTAssertNotNil(sut.rootTabViewModel.signInCover)
        XCTAssertFalse(sut.rootTabViewModel.isSignInExpiryMessageShown)
    }

    func test_signing_in_again_takes_the_message_away() {
        sessionService.expireSignIn()

        sessionService.send(state: .signedIn(displayName: "Casey"))

        XCTAssertFalse(sut.rootTabViewModel.isSignInExpiryMessageShown)
    }

    @MainActor
    func test_signing_out_shows_no_expiry_message() async throws {
        try await sessionService.signOut()

        XCTAssertFalse(sut.rootTabViewModel.isSignInExpiryMessageShown)
    }
}
