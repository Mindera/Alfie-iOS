import AlicerceLogging
@testable import Core
import Foundation
import Mocks
import Model
import XCTest

final class BFFClientServiceWebViewConfigTests: XCTestCase {
    private var networkClient: RecordingNetworkClient!
    private var mockApiKeyService: MockBFFApiKeyService!
    private var customerSessionStore: InMemoryCustomerSessionStore!
    private var sut: BFFClientService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        networkClient = RecordingNetworkClient()
        mockApiKeyService = MockBFFApiKeyService()
        customerSessionStore = InMemoryCustomerSessionStore()
        sut = BFFClientService(
            url: try XCTUnwrap(URL(string: "https://www.endpoint.com/")),
            logRequests: false,
            dependencies: BFFClientDependencyContainer(
                reachabilityService: MockReachabilityService(),
                restNetworkClient: networkClient,
                apiKeyService: mockApiKeyService,
                customerSessionStore: customerSessionStore
            ),
            log: Log.DummyLogger()
        )
    }

    override func tearDownWithError() throws {
        sut = nil
        networkClient = nil
        mockApiKeyService = nil
        customerSessionStore = nil
        try super.tearDownWithError()
    }

    func test_the_web_view_config_request_carries_the_current_api_key() async {
        mockApiKeyService.currentApiKey = "abc-123"

        _ = try? await sut.getWebViewConfig()

        XCTAssertEqual(networkClient.receivedTokens, ["abc-123"])
    }

    func test_the_web_view_config_request_carries_no_key_when_there_is_none() async {
        mockApiKeyService.currentApiKey = nil

        _ = try? await sut.getWebViewConfig()

        XCTAssertEqual(networkClient.receivedTokens, [nil])
    }

    /// The config names no Customer, and this call has no way to report a dead token as Sign-in
    /// expiry, so the customer token stays out of it (#307).
    func test_the_web_view_config_request_carries_the_api_key_rather_than_the_customer_token_while_signed_in() async throws {
        mockApiKeyService.currentApiKey = "abc-123"
        try customerSessionStore.save(
            StoredCustomerSession(token: "customer-token", expiresAt: .distantFuture, displayName: "Casey")
        )

        _ = try? await sut.getWebViewConfig()

        XCTAssertEqual(networkClient.receivedTokens, ["abc-123"])
    }
}

private final class RecordingNetworkClient: NetworkClientProtocol {
    private(set) var receivedTokens: [String?] = []

    func getData<T: Decodable>(from url: URL, authenticationToken: String?) async throws -> T {
        receivedTokens.append(authenticationToken)
        throw URLError(.badServerResponse)
    }

    func sendData<T: Encodable>(_ data: T, to url: URL, authenticationToken: String?) async throws {
        receivedTokens.append(authenticationToken)
    }
}
