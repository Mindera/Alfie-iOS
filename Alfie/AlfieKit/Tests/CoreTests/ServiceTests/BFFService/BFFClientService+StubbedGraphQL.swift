import AlicerceLogging
@testable import Core
import Foundation
import Mocks
import Model
import XCTest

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
