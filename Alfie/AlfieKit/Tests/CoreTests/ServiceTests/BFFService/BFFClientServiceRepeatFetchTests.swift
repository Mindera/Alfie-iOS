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
        sut = try .overStubbedGraphQL()
    }

    override func tearDownWithError() throws {
        StubGraphQLProtocol.reset()
        sut = nil
        try super.tearDownWithError()
    }

    // A refresh must reach the BFF, never an in-memory answer (#218).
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
