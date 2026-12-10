import Mocks
import Model
import SwiftUI
import XCTest
@testable import MyAccount

final class AccountViewModelTests: XCTestCase {
    private var mockConfigurationService: MockConfigurationService!
    private var mockSessionService: MockSessionService!
    private var capturedPresent: PresentCover?
    private var capturedSignInPresent: PresentCover?
    private var sut: AccountViewModel!

    override func setUp() {
        super.setUp()
        mockConfigurationService = MockConfigurationService()
        mockSessionService = MockSessionService()
        sut = AccountViewModel(
            dependencies: MyAccountDependencyContainer(
                configurationService: mockConfigurationService,
                sessionService: mockSessionService,
                makeSettingsView: { [weak self] present in
                    self?.capturedPresent = present
                    return AnyView(EmptyView())
                },
                makeSignInView: { [weak self] present in
                    self?.capturedSignInPresent = present
                    return AnyView(EmptyView())
                }
            ),
            navigate: { _ in }
        )
    }

    override func tearDown() {
        sut = nil
        mockSessionService = nil
        mockConfigurationService = nil
        capturedPresent = nil
        capturedSignInPresent = nil
        super.tearDown()
    }

    func test_section_list_contains_settings() {
        XCTAssertTrue(sut.sectionList.contains(.settings))
    }

    func test_session_section_is_sign_in_when_signed_out() {
        XCTAssertEqual(sut.sessionSection, .signIn)
    }

    func test_session_section_is_sign_out_when_signed_in() {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))

        XCTAssertEqual(sut.sessionSection, .signOut)
    }

    func test_greeting_is_absent_when_signed_out() {
        XCTAssertNil(sut.greeting)
    }

    func test_greeting_names_the_customer_when_signed_in() {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))

        XCTAssertEqual(sut.greeting, "Hi, Casey")
    }

    func test_greeting_falls_back_to_the_email_the_session_signed_in_under() {
        mockSessionService.send(state: .signedIn(displayName: "casey@example.com"))

        XCTAssertEqual(sut.greeting, "Hi, casey@example.com")
    }

    func test_did_tap_sign_in_presents_sign_in_and_leaves_the_shopper_signed_out() {
        sut.didTapSignIn()

        XCTAssertNotNil(sut.fullScreenCover)
        XCTAssertEqual(mockSessionService.state, .signedOut)
    }

    func test_presenting_nil_dismisses_sign_in() {
        sut.didTapSignIn()

        capturedSignInPresent?(nil)

        XCTAssertNil(sut.fullScreenCover)
    }

    @MainActor
    func test_did_tap_sign_out_signs_the_shopper_out() async {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))

        await sut.didTapSignOut()

        XCTAssertEqual(mockSessionService.state, .signedOut)
        XCTAssertEqual(sut.sessionSection, .signIn)
        XCTAssertNil(sut.greeting)
    }

    @MainActor
    func test_a_failed_sign_out_keeps_the_shopper_signed_in_and_says_so() async {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))
        mockSessionService.onSignOutCalled = { throw BFFRequestError(type: .generic) }

        await sut.didTapSignOut()

        XCTAssertTrue(sut.hasSignOutFailed)
        XCTAssertEqual(sut.sessionSection, .signOut)
        XCTAssertEqual(sut.greeting, "Hi, Casey")
    }

    @MainActor
    func test_a_second_tap_while_signing_out_does_not_sign_out_again() async {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))
        var signOutCount = 0
        var signOutsInFlight: [CheckedContinuation<Void, Never>] = []
        mockSessionService.onSignOutCalled = { @MainActor in
            signOutCount += 1
            await withCheckedContinuation { signOutsInFlight.append($0) }
        }
        let firstTap = Task { await sut.didTapSignOut() }
        while signOutsInFlight.isEmpty {
            await Task.yield()
        }

        let secondTap = Task { await sut.didTapSignOut() }
        for _ in 0..<10 {
            await Task.yield()
        }
        signOutsInFlight.forEach { $0.resume() }
        await firstTap.value
        await secondTap.value

        XCTAssertEqual(signOutCount, 1)
        XCTAssertEqual(sut.sessionSection, .signIn)
    }

    @MainActor
    func test_sign_out_can_be_tried_again_after_it_failed() async {
        mockSessionService.send(state: .signedIn(displayName: "Casey"))
        mockSessionService.onSignOutCalled = { throw BFFRequestError(type: .generic) }
        await sut.didTapSignOut()
        mockSessionService.onSignOutCalled = nil

        await sut.didTapSignOut()

        XCTAssertEqual(sut.sessionSection, .signIn)
    }

    /// Sign Out is its own group in the design, so it must not be repeated in the list above it.
    func test_section_list_excludes_the_session_section() {
        XCTAssertFalse(sut.sectionList.contains(.signIn))
        XCTAssertFalse(sut.sectionList.contains(.signOut))
    }

    func test_section_list_follows_the_design_order() {
        XCTAssertEqual(
            sut.sectionList,
            [.personalInformation, .orders, .wallet, .addressBook, .settings]
        )
    }

    func test_wishlist_sits_between_orders_and_wallet_when_available() {
        mockConfigurationService.forcedFeatureAvailabilitySubject.send([.wishlist: true])

        XCTAssertEqual(
            sut.sectionList,
            [.personalInformation, .orders, .wishlist, .wallet, .addressBook, .settings]
        )
    }

    func test_did_tap_settings_presents_the_settings_full_screen_cover() {
        XCTAssertNil(sut.fullScreenCover)
        sut.didTapSettings()
        XCTAssertNotNil(sut.fullScreenCover)
    }

    func test_presenting_nil_dismisses_the_settings_full_screen_cover() {
        sut.didTapSettings()
        XCTAssertNotNil(sut.fullScreenCover)

        capturedPresent?(nil)

        XCTAssertNil(sut.fullScreenCover)
    }
}
