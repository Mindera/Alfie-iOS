import Mocks
import Model
import XCTest
@testable import Alfie

final class PlatformDataResetTests: XCTestCase {
    private var userDefaults: MockUserDefaults!
    private var installIdentity: MockInstallIdentity!
    private var installIdentityResetCount: Int!
    private var sut: PlatformDataReset!

    override func setUpWithError() throws {
        try super.setUpWithError()
        userDefaults = MockUserDefaults.storing()
        installIdentityResetCount = 0
        installIdentity = MockInstallIdentity()
        installIdentity.onResetCalled = { [unowned self] in installIdentityResetCount += 1 }
        sut = PlatformDataReset(userDefaults: userDefaults)
    }

    override func tearDownWithError() throws {
        sut = nil
        userDefaults = nil
        installIdentity = nil
        installIdentityResetCount = nil
        try super.tearDownWithError()
    }

    func test_scheduled_reset_clears_the_cart_id_and_wishlist_items_at_launch() {
        userDefaults.forcedValueForKey["cartId"] = "cart-1"
        userDefaults.forcedValueForKey["wishlistItems"] = Data([1])
        sut.schedule()

        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertNil(userDefaults.forcedValueForKey["cartId"])
        XCTAssertNil(userDefaults.forcedValueForKey["wishlistItems"])
    }

    /// With a new install id the stored sign-in is no longer of this install, so the old endpoint's
    /// customer token is never sent to the new one (#313, stories 12 and 13).
    func test_scheduled_reset_resets_the_install_identity_at_launch() {
        sut.schedule()

        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertEqual(installIdentityResetCount, 1)
    }

    func test_the_install_identity_is_kept_at_launch_when_no_reset_is_scheduled() {
        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertEqual(installIdentityResetCount, 0)
    }

    func test_a_reset_that_could_not_reset_the_install_identity_runs_again_at_the_next_launch() {
        installIdentity.onResetCalled = { throw CocoaError(.fileWriteNoPermission) }
        sut.schedule()
        sut.runIfScheduled(resetting: installIdentity)
        installIdentity.onResetCalled = { [unowned self] in installIdentityResetCount += 1 }

        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertEqual(installIdentityResetCount, 1)
    }

    func test_cart_id_and_wishlist_written_after_saving_an_endpoint_are_cleared_at_the_next_launch() {
        let endpointService = ApiEndpointService(userDefaults: userDefaults) {}
        endpointService.saveApiEndpointAndCloseApp(.dev)
        userDefaults.set("cart-written-before-exit", for: "cartId")
        userDefaults.set(Data([1]), for: "wishlistItems")

        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertNil(userDefaults.forcedValueForKey["cartId"])
        XCTAssertNil(userDefaults.forcedValueForKey["wishlistItems"])
    }

    func test_reset_is_not_repeated_at_the_launch_after_it_ran() {
        sut.schedule()
        sut.runIfScheduled(resetting: installIdentity)
        userDefaults.set("cart-on-new-endpoint", for: "cartId")
        userDefaults.set(Data([2]), for: "wishlistItems")

        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertEqual(userDefaults.forcedValueForKey["cartId"] as? String, "cart-on-new-endpoint")
        XCTAssertEqual(userDefaults.forcedValueForKey["wishlistItems"] as? Data, Data([2]))
    }

    func test_cart_id_and_wishlist_are_kept_at_launch_when_no_reset_is_scheduled() {
        userDefaults.forcedValueForKey["cartId"] = "cart-1"
        userDefaults.forcedValueForKey["wishlistItems"] = Data([1])

        sut.runIfScheduled(resetting: installIdentity)

        XCTAssertEqual(userDefaults.forcedValueForKey["cartId"] as? String, "cart-1")
        XCTAssertEqual(userDefaults.forcedValueForKey["wishlistItems"] as? Data, Data([1]))
    }
}
