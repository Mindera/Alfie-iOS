import TestUtils
import XCTest
import Mocks
import Model
@testable import Alfie

final class ApiEndpointServiceTests: XCTestCase {
    private static let userDefaultsSuiteName = "com.alfie.test.defaults"
    private static let userDefaultsKey = "com.alfie.test.api.endpoint"
    private static let customUrlUserDefaultsKey = "com.alfie.test.api.endpoint.custom"
    private var sut: ApiEndpointService!
    private var userDefaults: UserDefaults!
    private var closeAppCallCount = 0

    override func setUpWithError() throws {
        try super.setUpWithError()
        userDefaults = UserDefaults.init(suiteName: Self.userDefaultsSuiteName)
        closeAppCallCount = 0
        // Init the sut in every test individually
    }

    override func tearDownWithError() throws {
        sut = nil
        userDefaults.removePersistentDomain(forName: Self.userDefaultsSuiteName)
        userDefaults.removeSuite(named: Self.userDefaultsSuiteName)
        userDefaults = nil
        try super.tearDownWithError()
    }

    func test_reads_current_endpoint_on_init() {
        ApiEndpointOption.allCases.prefix(upTo: ApiEndpointOption.allCases.count - 1).forEach { option in
            let url = ApiEndpointUrl.url(for: option)
            userDefaults.setValue(url, forKey: Self.userDefaultsKey)
            createSut()
            XCTAssertEqual(sut.currentApiEndpoint, option)
        }
    }

    func test_reads_current_custom_endpoint_on_init() {
        let urlString = "https://www.endpoint.com"
        userDefaults.setValue(urlString, forKey: Self.userDefaultsKey)
        createSut()
        XCTAssertEqual(sut.currentApiEndpoint, .custom(url: URL(string: urlString)))
    }

    func test_sets_default_endpoint_on_init_when_no_userdefaults_are_set() {
        createSut()
        XCTAssertEqual(sut.currentApiEndpoint, ApiEndpointOption.dev)
    }

    func test_returns_correct_endpoint_url_for_each_available_option() {
        createSut()

        ApiEndpointOption.allCases.forEach { option in
            let url = sut.apiEndpoint(for: option).absoluteString
            let expectedUrl = ApiEndpointUrl.url(for: option)
            XCTAssertEqual(url, expectedUrl)
        }
    }

    func test_saves_selected_endpoint_url_to_userdefaults() {
        createSut()
        let selectedOption = ApiEndpointOption.dev
        sut.saveApiEndpointAndCloseApp(selectedOption)
        let expectedUrl = ApiEndpointUrl.url(for: selectedOption)
        XCTAssertEqual(userDefaults.value(forKey: Self.userDefaultsKey) as? String, expectedUrl)
    }

    func test_can_save_an_empty_custom_url_to_userdefaults_using_default_placeholder() {
        createSut()
        sut.saveApiEndpointAndCloseApp(.custom(url: nil))
        let expectedUrl = ApiEndpointUrl.url(for: .custom(url: nil))
        XCTAssertEqual(userDefaults.value(forKey: Self.userDefaultsKey) as? String, expectedUrl)
    }

    func test_can_save_a_custom_url_to_userdefaults() {
        createSut()
        let urlString = "https://www.endpoint.com"
        sut.saveApiEndpointAndCloseApp(.custom(url: URL(string: urlString)!))
        XCTAssertEqual(userDefaults.value(forKey: Self.userDefaultsKey) as? String, urlString)
    }

    func test_remembers_the_custom_url_after_switching_to_another_endpoint() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        let mockUserDefaults = MockUserDefaults.storing()
        createSut(userDefaults: mockUserDefaults)
        sut.saveApiEndpointAndCloseApp(.custom(url: url))
        sut.saveApiEndpointAndCloseApp(.dev)

        createSut(userDefaults: mockUserDefaults)

        XCTAssertEqual(sut.currentApiEndpoint, .dev)
        XCTAssertEqual(sut.lastCustomApiEndpoint, url)
    }

    func test_remembers_a_custom_url_that_was_active_before_it_was_stored_separately() throws {
        let urlString = "https://www.endpoint.com"
        let mockUserDefaults = MockUserDefaults.storing()
        mockUserDefaults.forcedValueForKey[Self.userDefaultsKey] = urlString
        createSut(userDefaults: mockUserDefaults)
        sut.saveApiEndpointAndCloseApp(.dev)

        createSut(userDefaults: mockUserDefaults)

        XCTAssertEqual(sut.lastCustomApiEndpoint, URL(string: urlString))
    }

    func test_has_no_remembered_custom_url_when_none_was_saved() {
        createSut(userDefaults: MockUserDefaults())

        XCTAssertNil(sut.lastCustomApiEndpoint)
    }

    func test_a_new_instance_reads_the_saved_custom_endpoint() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        let mockUserDefaults = MockUserDefaults.storing()
        createSut(userDefaults: mockUserDefaults)
        sut.saveApiEndpointAndCloseApp(.custom(url: url))

        createSut(userDefaults: mockUserDefaults)

        XCTAssertEqual(sut.currentApiEndpoint, .custom(url: url))
    }

    func test_saving_an_endpoint_clears_the_stored_cart_id_and_wishlist_items() {
        let mockUserDefaults = MockUserDefaults.storing()
        mockUserDefaults.forcedValueForKey[StorageKey.cartId.rawValue] = "cart-1"
        mockUserDefaults.forcedValueForKey[StorageKey.wishlistItems.rawValue] = Data([1])
        createSut(userDefaults: mockUserDefaults)

        sut.saveApiEndpointAndCloseApp(.dev)

        XCTAssertNil(mockUserDefaults.forcedValueForKey[StorageKey.cartId.rawValue])
        XCTAssertNil(mockUserDefaults.forcedValueForKey[StorageKey.wishlistItems.rawValue])
    }

    func test_asks_for_the_app_to_close_once_when_saving_an_endpoint() {
        createSut()

        sut.saveApiEndpointAndCloseApp(.dev)

        XCTAssertEqual(closeAppCallCount, 1)
    }

    // MARK: - Private

    private func createSut(userDefaults: UserDefaultsProtocol? = nil) {
        sut = .init(
            userDefaults: userDefaults ?? self.userDefaults,
            userDefaultsKey: Self.userDefaultsKey,
            customUrlUserDefaultsKey: Self.customUrlUserDefaultsKey
        ) { [weak self] in
            self?.closeAppCallCount += 1
        }
    }
}
