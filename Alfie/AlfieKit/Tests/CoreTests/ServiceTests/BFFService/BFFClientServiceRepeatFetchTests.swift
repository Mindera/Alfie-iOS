import AlicerceLogging
@testable import Core
import Foundation
import Mocks
import Model
import XCTest

final class BFFClientServiceRepeatFetchTests: XCTestCase {
    private var sut: BFFClientService!

    override func setUpWithError() throws {
        try super.setUpWithError()
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubGraphQLProtocol.self]
        sut = BFFClientService(
            url: try XCTUnwrap(URL(string: "https://www.endpoint.com/")),
            sessionConfiguration: configuration,
            logRequests: false,
            dependencies: BFFClientDependencyContainer(
                reachabilityService: MockReachabilityService(),
                restNetworkClient: NetworkClient(log: Log.DummyLogger()),
                apiKeyService: MockBFFApiKeyService()
            ),
            log: Log.DummyLogger()
        )
    }

    override func tearDownWithError() throws {
        StubGraphQLProtocol.reset()
        sut = nil
        try super.tearDownWithError()
    }

    func test_product_list_repeated_with_identical_arguments_reaches_the_network_each_time() async throws {
        StubGraphQLProtocol.response = .graphQL("""
        {"data":{"productList":{"__typename":"ProductListing","totalCount":0,\
        "pageInfo":{"__typename":"PageInfo","endCursor":null,"hasNextPage":false},"products":[]}}}
        """)
        try await fetchWomenListing()

        try await fetchWomenListing()

        XCTAssertEqual(StubGraphQLProtocol.requestCount, 2)
    }

    private func fetchWomenListing() async throws {
        _ = try await sut.productList(collectionHandle: "women", after: nil, limit: 20, sort: nil, filters: nil)
    }
}
