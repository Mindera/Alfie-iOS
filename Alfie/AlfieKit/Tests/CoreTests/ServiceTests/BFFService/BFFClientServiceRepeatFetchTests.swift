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
        configuration.protocolClasses = [CountingGraphQLProtocol.self]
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
        CountingGraphQLProtocol.reset()
        sut = nil
        try super.tearDownWithError()
    }

    func test_product_list_repeated_with_identical_arguments_reaches_the_network_each_time() async throws {
        CountingGraphQLProtocol.body = """
        {"data":{"productList":{"__typename":"ProductListing","totalCount":0,\
        "pageInfo":{"__typename":"PageInfo","endCursor":null,"hasNextPage":false},"products":[]}}}
        """
        _ = try await sut.productList(collectionHandle: "women", after: nil, limit: 20, sort: nil, filters: nil)

        _ = try await sut.productList(collectionHandle: "women", after: nil, limit: 20, sort: nil, filters: nil)

        XCTAssertEqual(CountingGraphQLProtocol.requestCount, 2)
    }
}

private final class CountingGraphQLProtocol: URLProtocol {
    private static let lock = NSLock()
    private static var storedBody = ""
    private static var storedRequestCount = 0

    static var body: String {
        get { lock.withLock { storedBody } }
        set { lock.withLock { storedBody = newValue } }
    }

    static var requestCount: Int {
        lock.withLock { storedRequestCount }
    }

    static func reset() {
        lock.withLock {
            storedBody = ""
            storedRequestCount = 0
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client else { return }
        let body = Self.lock.withLock {
            Self.storedRequestCount += 1
            return Self.storedBody
        }
        let httpResponse = HTTPURLResponse(
            url: request.url ?? URL(fileURLWithPath: "/"),
            statusCode: 200,
            httpVersion: nil,
            headerFields: ["Content-Type": "application/json"]
        )
        if let httpResponse {
            client.urlProtocol(self, didReceive: httpResponse, cacheStoragePolicy: .notAllowed)
        }
        client.urlProtocol(self, didLoad: Data(body.utf8))
        client.urlProtocolDidFinishLoading(self)
    }

    override func stopLoading() { }
}
