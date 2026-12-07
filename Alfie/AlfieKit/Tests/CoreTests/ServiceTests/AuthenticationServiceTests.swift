@testable import Core
import Mocks
import XCTest

final class AuthenticationServiceTests: XCTestCase {
    private var mockSessionService: MockSessionService!
    private var sut: AuthenticationService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockSessionService = MockSessionService()
        sut = AuthenticationService(sessionService: mockSessionService)
    }

    override func tearDownWithError() throws {
        sut = nil
        mockSessionService = nil
        try super.tearDownWithError()
    }

    func test_shopper_is_not_signed_in_while_the_session_is_signed_out() {
        XCTAssertFalse(sut.isUserSignedIn)
    }

    func test_shopper_is_signed_in_once_the_session_signs_in() {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))

        XCTAssertTrue(sut.isUserSignedIn)
    }

    @MainActor
    func test_shopper_is_no_longer_signed_in_after_the_session_signs_out() {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))

        mockSessionService.signOut()

        XCTAssertFalse(sut.isUserSignedIn)
    }
}
