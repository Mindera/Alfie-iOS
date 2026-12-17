import DebugMenu
import Mocks
import Model
import TestUtils
import XCTest

final class EndpointSelectionViewModelTests: XCTestCase {
    private var sut: DebugMenu.EndpointSelectionViewModel!
    private var mockEndpointService: MockApiEndpointService!
    private var mockApiKeyService: MockBFFApiKeyService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        mockEndpointService = MockApiEndpointService()
        mockApiKeyService = MockBFFApiKeyService()
        // Init the sut in every test individually
    }

    override func tearDownWithError() throws {
        sut = nil
        mockEndpointService = nil
        mockApiKeyService = nil
        try super.tearDownWithError()
    }

    func test_reads_current_endpoint_on_init() {
        mockEndpointService.currentApiEndpoint = .custom(url: nil)
        sut = makeSut()
        XCTAssertEqual(sut.selectedEndpointOption, .custom(url: nil))
    }

    func test_reads_custom_endpoint_url_on_init() throws {
        let urlString = "https://www.endpoint.com"
        let url = try XCTUnwrap(URL(string: urlString))
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        sut = makeSut()
        XCTAssertEqual(sut.selectedEndpointOption, .custom(url: url))
        XCTAssertEqual(sut.customEndpointUrl, urlString)
    }

    func test_sets_default_custom_url_on_init_when_custom_option_is_not_selected() throws {
        let urlString = "https://www.endpoint.com"
        mockEndpointService.currentApiEndpoint = .dev
        mockEndpointService.onApiEndpointForOptionCalled = { _ in
            URL(string: urlString)!
        }
        sut = makeSut()
        XCTAssertEqual(sut.customEndpointUrl, urlString)
    }

    func test_shows_url_error_when_saving_empty_url() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = ""
        sut.didTapSave()
        XCTAssertTrue(sut.shouldShowUrlError)
    }

    func test_clears_url_error_when_dismissing() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = ""
        sut.didTapSave()
        XCTAssertTrue(sut.shouldShowUrlError)
        sut.didDismissError()
        XCTAssertFalse(sut.shouldShowUrlError)
    }

    func test_shows_success_when_saving() {
        sut = makeSut()
        sut.selectedEndpointOption = .dev
        sut.didTapSave()
        XCTAssertTrue(sut.shouldShowSuccess)
    }

    func test_input_is_disabled_when_saving() {
        sut = makeSut()
        sut.selectedEndpointOption = .dev
        sut.didTapSave()
        XCTAssertTrue(sut.isInputDisabled)
    }

    func test_input_is_disabled_when_selected_option_is_not_custom() {
        sut = makeSut()
        sut.selectedEndpointOption = .dev
        XCTAssertTrue(sut.isInputDisabled)
    }

    func test_input_is_enabled_when_selected_option_is_custom() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        XCTAssertFalse(sut.isInputDisabled)
    }

    func test_save_button_is_disabled_when_saving() throws {
        mockEndpointService.currentApiEndpoint = .custom(url: try XCTUnwrap(URL(string: "https://www.endpoint.com")))
        sut = makeSut()
        sut.selectedEndpointOption = .dev
        XCTAssertFalse(sut.isSaveDisabled)

        sut.didTapSave()

        XCTAssertTrue(sut.isSaveDisabled)
    }

    func test_save_button_is_disabled_when_current_option_equals_selected_option() {
        mockEndpointService.currentApiEndpoint = .dev
        sut = makeSut()
        sut.selectedEndpointOption = .dev
        XCTAssertTrue(sut.isSaveDisabled)
    }

    func test_save_button_is_disabled_when_current_custom_url_equals_entered_url() {
        let urlString = "https://www.endpoint.com"
        let url = URL(string: urlString)!
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = urlString
        XCTAssertTrue(sut.isSaveDisabled)
    }

    func test_save_button_is_enabled_when_current_custom_url_is_different_from_entered_url() {
        let originalUrlString = "https://www.endpoint.com"
        let alternativeUrlString = "https://www.other-endpoint.com"
        let url = URL(string: originalUrlString)!
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = alternativeUrlString
        XCTAssertFalse(sut.isSaveDisabled)
    }

    func test_save_button_is_enabled_when_current_custom_option_has_nil_url() {
        mockEndpointService.currentApiEndpoint = .custom(url: nil)
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        XCTAssertFalse(sut.isSaveDisabled)
    }

    func test_reports_all_endpoint_options_as_available() {
        sut = makeSut()
        XCTAssertEqual(sut.availableEndpointOptions, ApiEndpointOption.allCases)
    }

    func test_reports_all_endpoint_options_as_selectable() {
        sut = makeSut()
        XCTAssertEqual(sut.disabledEndpointOptions, [])
    }

    func test_reports_no_endpoint_options_as_selectable_when_saving() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = "https://www.endpoint.com"
        sut.didTapSave()
        XCTAssertEqual(sut.disabledEndpointOptions, ApiEndpointOption.allCases)
    }

    func test_does_nothing_when_no_option_is_selected_when_saving() {
        sut = makeSut()
        sut.selectedEndpointOption = nil
        sut.didTapSave()
        XCTAssertFalse(sut.shouldShowUrlError)
        XCTAssertFalse(sut.shouldShowSuccess)
    }

    func test_saves_selected_option_on_service() throws {
        mockEndpointService.currentApiEndpoint = .custom(url: try XCTUnwrap(URL(string: "https://www.endpoint.com")))
        let expectation = expectation(description: "Wait for service call")
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { option in
            XCTAssertEqual(option, .dev)
            expectation.fulfill()
        }

        sut = makeSut()
        sut.selectedEndpointOption = .dev
        sut.didTapSave()
        wait(for: [expectation], timeout: .default)
    }

    func test_saves_selected_custom_option_with_url_on_service() {
        let urlString = "https://www.endpoint.com"
        let url = URL(string: urlString)!
        let expectation = expectation(description: "Wait for service call")
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { option in
            XCTAssertEqual(option, .custom(url: url))
            expectation.fulfill()
        }

        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = urlString
        sut.didTapSave()
        wait(for: [expectation], timeout: .default)
    }

    func test_reads_stored_api_key_on_init() {
        mockApiKeyService.storedApiKey = "abc-123"

        sut = makeSut()

        XCTAssertEqual(sut.bffApiKey, "abc-123")
    }

    func test_saves_api_key_on_service() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = "https://www.endpoint.com"
        sut.bffApiKey = "abc-123"

        sut.didTapSave()

        XCTAssertEqual(mockApiKeyService.storedApiKey, "abc-123")
    }

    func test_saving_only_the_api_key_closes_the_app() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        let close = expectation(description: "The app is asked to close")
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { option in
            XCTAssertEqual(option.customUrl, url)
            close.fulfill()
        }
        sut = makeSut()
        sut.bffApiKey = "abc-123"

        sut.didTapSave()

        wait(for: [close], timeout: .default)
        XCTAssertTrue(sut.shouldShowSuccess)
    }

    func test_the_saved_message_is_shown_before_the_app_is_asked_to_close() {
        var messageWasShownWhenAskedToClose: Bool?
        sut = makeSut()
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { [unowned self] _ in
            messageWasShownWhenAskedToClose = sut.shouldShowSuccess
        }
        sut.selectedEndpointOption = .dev

        sut.didTapSave()

        XCTAssertEqual(messageWasShownWhenAskedToClose, true)
    }

    func test_saves_a_custom_url_with_a_blank_api_key() throws {
        let urlString = "https://www.endpoint.com"
        let saved = expectation(description: "The endpoint is saved")
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { option in
            XCTAssertEqual(option.customUrl?.absoluteString, urlString)
            saved.fulfill()
        }
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = urlString

        sut.didTapSave()

        wait(for: [saved], timeout: .default)
        XCTAssertFalse(sut.shouldShowUrlError)
    }

    func test_save_button_is_enabled_when_only_the_api_key_changed() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        sut = makeSut()

        sut.bffApiKey = "abc-123"

        XCTAssertFalse(sut.isSaveDisabled)
    }

    func test_save_button_stays_disabled_when_the_api_key_edit_is_only_whitespace() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        sut = makeSut()

        sut.bffApiKey = "   "

        XCTAssertTrue(sut.isSaveDisabled)
    }

    /// An invalid URL aborts the whole save, so the key must not be written either — otherwise the
    /// error snackbar would be lying about what was persisted.
    func test_an_invalid_custom_url_saves_no_api_key() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = ""
        sut.bffApiKey = "abc-123"

        sut.didTapSave()

        XCTAssertTrue(sut.shouldShowUrlError)
        XCTAssertNil(mockApiKeyService.storedApiKey)
    }

    func test_shows_the_remembered_custom_url_and_key_when_another_endpoint_is_active() throws {
        let urlString = "https://www.endpoint.com"
        mockEndpointService.currentApiEndpoint = .dev
        mockEndpointService.lastCustomApiEndpoint = try XCTUnwrap(URL(string: urlString))
        mockApiKeyService.storedApiKey = "abc-123"

        sut = makeSut()

        XCTAssertEqual(sut.customEndpointUrl, urlString)
        XCTAssertEqual(sut.bffApiKey, "abc-123")
    }

    func test_reselecting_custom_saves_the_remembered_custom_url() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        mockEndpointService.currentApiEndpoint = .dev
        mockEndpointService.lastCustomApiEndpoint = url
        var savedOption: ApiEndpointOption?
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { savedOption = $0 }
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)

        sut.didTapSave()

        XCTAssertEqual(savedOption?.customUrl, url)
    }

    func test_an_api_key_edited_before_leaving_custom_is_not_saved() throws {
        let url = try XCTUnwrap(URL(string: "https://www.endpoint.com"))
        mockEndpointService.currentApiEndpoint = .custom(url: url)
        mockApiKeyService.storedApiKey = "abc-123"
        sut = makeSut()
        sut.bffApiKey = "edited"
        sut.selectedEndpointOption = .dev

        sut.didTapSave()

        XCTAssertEqual(mockApiKeyService.storedApiKey, "abc-123")
    }

    func test_save_button_ignores_an_api_key_edit_when_custom_is_not_selected() {
        mockEndpointService.currentApiEndpoint = .dev
        sut = makeSut()

        sut.bffApiKey = "abc-123"

        XCTAssertTrue(sut.isSaveDisabled)
    }

    func test_a_custom_url_equal_to_a_preset_is_rejected_and_saves_nothing() throws {
        let devUrl = try XCTUnwrap(URL(string: "http://localhost:3000/"))
        mockEndpointService.currentApiEndpoint = .dev
        mockEndpointService.onApiEndpointForOptionCalled = { _ in devUrl }
        var savedOption: ApiEndpointOption?
        mockEndpointService.onSaveApiEndpointAndCloseAppCalled = { savedOption = $0 }
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.bffApiKey = "abc-123"

        sut.didTapSave()

        XCTAssertEqual(sut.urlError, .matchesPreset)
        XCTAssertFalse(sut.shouldShowSuccess)
        XCTAssertNil(savedOption)
        XCTAssertNil(mockApiKeyService.storedApiKey)
    }

    func test_an_unparseable_custom_url_reports_an_invalid_url() {
        sut = makeSut()
        sut.selectedEndpointOption = .custom(url: nil)
        sut.customEndpointUrl = ""

        sut.didTapSave()

        XCTAssertEqual(sut.urlError, .invalid)
    }

    private func makeSut() -> DebugMenu.EndpointSelectionViewModel {
        .init(
            apiEndpointService: mockEndpointService,
            apiKeyService: mockApiKeyService
        )
    }
}
