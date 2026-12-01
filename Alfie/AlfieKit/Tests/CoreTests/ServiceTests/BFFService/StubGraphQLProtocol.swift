import AlicerceLogging
@testable import Core
import Foundation
import Mocks
import Model
import XCTest

final class StubGraphQLProtocol: URLProtocol {
    enum Response {
        case graphQL(String)
        case failure(Error)
    }

    private static let lock = NSLock()
    private static var storedResponse: Response?
    private static var storedRequestCount = 0

    static var response: Response? {
        get { lock.withLock { storedResponse } }
        set { lock.withLock { storedResponse = newValue } }
    }

    static var requestCount: Int {
        lock.withLock { storedRequestCount }
    }

    static func reset() {
        lock.withLock {
            storedResponse = nil
            storedRequestCount = 0
        }
    }

    override class func canInit(with request: URLRequest) -> Bool { true }
    override class func canonicalRequest(for request: URLRequest) -> URLRequest { request }

    override func startLoading() {
        guard let client else { return }
        let response = Self.lock.withLock {
            Self.storedRequestCount += 1
            return Self.storedResponse
        }
        switch response {
        case .graphQL(let body):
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

        case .failure(let error):
            client.urlProtocol(self, didFailWithError: error)

        case nil:
            client.urlProtocol(self, didFailWithError: URLError(.resourceUnavailable))
        }
    }

    override func stopLoading() { }
}

extension BFFClientService {
    static func overStubbedGraphQL(errorReporter: BFFErrorReporterProtocol? = nil) throws -> BFFClientService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubGraphQLProtocol.self]
        return BFFClientService(
            url: try XCTUnwrap(URL(string: "https://www.endpoint.com/")),
            sessionConfiguration: configuration,
            logRequests: false,
            dependencies: BFFClientDependencyContainer(
                reachabilityService: MockReachabilityService(),
                restNetworkClient: NetworkClient(log: Log.DummyLogger()),
                apiKeyService: MockBFFApiKeyService(),
                errorReporter: errorReporter
            ),
            log: Log.DummyLogger()
        )
    }
}
