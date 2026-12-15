import Foundation
import Model
import Utils

public final class BFFClientDependencyContainer {
    public var reachabilityService: ReachabilityServiceProtocol
    public var restNetworkClient: NetworkClientProtocol
    public var apiKeyService: BFFApiKeyServiceProtocol
    public let customerSessionStore: CustomerSessionStoreProtocol
    public let errorReporter: BFFErrorReporterProtocol?
    private let now: () -> Date

    public init(
        reachabilityService: ReachabilityServiceProtocol,
        restNetworkClient: NetworkClientProtocol,
        apiKeyService: BFFApiKeyServiceProtocol,
        customerSessionStore: CustomerSessionStoreProtocol,
        errorReporter: BFFErrorReporterProtocol? = nil,
        now: @escaping () -> Date = Date.init
    ) {
        self.reachabilityService = reachabilityService
        self.restNetworkClient = restNetworkClient
        self.apiKeyService = apiKeyService
        self.customerSessionStore = customerSessionStore
        self.errorReporter = errorReporter
        self.now = now
    }

    var authorizationCredential: BFFCredential? {
        if let session = customerSessionStore.session, !session.isExpired(at: now()) {
            return .customerToken(session.token)
        }
        return apiKeyService.currentApiKey.map(BFFCredential.apiKey)
    }

    var expiredCustomerToken: String? {
        customerSessionStore.session.flatMap { $0.isExpired(at: now()) ? $0.token : nil }
    }
}
