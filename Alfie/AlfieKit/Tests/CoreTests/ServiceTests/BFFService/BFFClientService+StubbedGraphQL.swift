import AlicerceLogging
@testable import Core
import Foundation
import Mocks
import Model
import XCTest

extension BFFClientService {
    static func overStubbedGraphQL(
        errorReporter: BFFErrorReporterProtocol? = nil,
        apiKey: String? = nil,
        customerSessionStore: CustomerSessionStoreProtocol = InMemoryCustomerSessionStore(),
        now: @escaping () -> Date = { .distantPast }
    ) throws -> BFFClientService {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.protocolClasses = [StubGraphQLProtocol.self]
        return BFFClientService(
            url: try XCTUnwrap(URL(string: "https://www.endpoint.com/")),
            sessionConfiguration: configuration,
            logRequests: false,
            dependencies: BFFClientDependencyContainer(
                reachabilityService: MockReachabilityService(),
                restNetworkClient: NetworkClient(log: Log.DummyLogger()),
                apiKeyService: MockBFFApiKeyService(currentApiKey: apiKey),
                customerSessionStore: customerSessionStore,
                errorReporter: errorReporter,
                now: now
            ),
            log: Log.DummyLogger()
        )
    }
}
