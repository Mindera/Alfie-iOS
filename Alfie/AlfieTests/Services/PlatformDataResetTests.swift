import Mocks
import Model
import XCTest
@testable import Alfie

final class PlatformDataResetTests: XCTestCase {
    private var userDefaults: MockUserDefaults!
    private var sut: PlatformDataReset!

    override func setUpWithError() throws {
        try super.setUpWithError()
        userDefaults = MockUserDefaults.storing()
        sut = PlatformDataReset(userDefaults: userDefaults)
    }

    override func tearDownWithError() throws {
        sut = nil
        userDefaults = nil
        try super.tearDownWithError()
    }

    func test_scheduled_reset_clears_the_cart_id_and_wishlist_items_at_launch() {
        userDefaults.forcedValueForKey["cartId"] = "cart-1"
        userDefaults.forcedValueForKey["wishlistItems"] = Data([1])
        sut.schedule()

        sut.runIfScheduled()

        XCTAssertNil(userDefaults.forcedValueForKey["cartId"])
        XCTAssertNil(userDefaults.forcedValueForKey["wishlistItems"])
    }

    func test_scheduled_reset_clears_the_stored_sign_in_marker_at_launch() {
        userDefaults.forcedValueForKey["com.alfie.customer.session.marker"] = true
        sut.schedule()

        sut.runIfScheduled()

        XCTAssertNil(userDefaults.forcedValueForKey["com.alfie.customer.session.marker"])
    }

    func test_the_stored_sign_in_marker_is_kept_at_launch_when_no_reset_is_scheduled() {
        userDefaults.forcedValueForKey["com.alfie.customer.session.marker"] = true

        sut.runIfScheduled()

        XCTAssertEqual(userDefaults.forcedValueForKey["com.alfie.customer.session.marker"] as? Bool, true)
    }

    func test_cart_id_and_wishlist_written_after_saving_an_endpoint_are_cleared_at_the_next_launch() {
        let endpointService = ApiEndpointService(userDefaults: userDefaults) {}
        endpointService.saveApiEndpointAndCloseApp(.dev)
        userDefaults.set("cart-written-before-exit", for: "cartId")
        userDefaults.set(Data([1]), for: "wishlistItems")

        sut.runIfScheduled()

        XCTAssertNil(userDefaults.forcedValueForKey["cartId"])
        XCTAssertNil(userDefaults.forcedValueForKey["wishlistItems"])
    }

    func test_reset_is_not_repeated_at_the_launch_after_it_ran() {
        sut.schedule()
        sut.runIfScheduled()
        userDefaults.set("cart-on-new-endpoint", for: "cartId")
        userDefaults.set(Data([2]), for: "wishlistItems")

        sut.runIfScheduled()

        XCTAssertEqual(userDefaults.forcedValueForKey["cartId"] as? String, "cart-on-new-endpoint")
        XCTAssertEqual(userDefaults.forcedValueForKey["wishlistItems"] as? Data, Data([2]))
    }

    func test_cart_id_and_wishlist_are_kept_at_launch_when_no_reset_is_scheduled() {
        userDefaults.forcedValueForKey["cartId"] = "cart-1"
        userDefaults.forcedValueForKey["wishlistItems"] = Data([1])

        sut.runIfScheduled()

        XCTAssertEqual(userDefaults.forcedValueForKey["cartId"] as? String, "cart-1")
        XCTAssertEqual(userDefaults.forcedValueForKey["wishlistItems"] as? Data, Data([1]))
    }
}
