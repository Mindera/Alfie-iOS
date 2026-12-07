import Model
import Utils

public final class BFFClientDependencyContainer {
    public var reachabilityService: ReachabilityServiceProtocol
    public var restNetworkClient: NetworkClientProtocol
    public var apiKeyService: BFFApiKeyServiceProtocol
    public let customerSessionStore: CustomerSessionStoreProtocol
    public let errorReporter: BFFErrorReporterProtocol?

    public init(
        reachabilityService: ReachabilityServiceProtocol,
        restNetworkClient: NetworkClientProtocol,
        apiKeyService: BFFApiKeyServiceProtocol,
        customerSessionStore: CustomerSessionStoreProtocol,
        errorReporter: BFFErrorReporterProtocol? = nil
    ) {
        self.reachabilityService = reachabilityService
        self.restNetworkClient = restNetworkClient
        self.apiKeyService = apiKeyService
        self.customerSessionStore = customerSessionStore
        self.errorReporter = errorReporter
    }

    var authorizationCredential: String? {
        customerSessionStore.session?.token ?? apiKeyService.currentApiKey
    }
}
