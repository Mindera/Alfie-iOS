import Model

public final class HomeDependencyContainer {
    let configurationService: ConfigurationServiceProtocol
    let apiEndpointService: ApiEndpointServiceProtocol
    let bffApiKeyService: BFFApiKeyServiceProtocol

    public init(
        configurationService: ConfigurationServiceProtocol,
        apiEndpointService: ApiEndpointServiceProtocol,
        bffApiKeyService: BFFApiKeyServiceProtocol
    ) {
        self.configurationService = configurationService
        self.apiEndpointService = apiEndpointService
        self.bffApiKeyService = bffApiKeyService
    }
}
