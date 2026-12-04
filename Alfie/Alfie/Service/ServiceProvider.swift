import Core
import DeepLink
import Firebase
import Foundation
import Model
#if DEBUG
import Mocks
#endif
import Network
import Utils

final class ServiceProvider: ServiceProviderProtocol {
    let analytics: AlfieAnalyticsTracker
    let apiEndpointService: ApiEndpointServiceProtocol
    let bffApiKeyService: BFFApiKeyServiceProtocol
    let configurationService: ConfigurationServiceProtocol
    let deepLinkService: DeepLinkServiceProtocol
    let hapticsService: HapticsServiceProtocol
    let navigationService: NavigationServiceProtocol
    let recentsService: RecentsServiceProtocol?
    let reachabilityService: ReachabilityServiceProtocol
    let storageService: StorageServiceProtocol?
    let userDefaults: UserDefaultsProtocol
    let productService: ProductServiceProtocol
    let webUrlProvider: WebURLProviderProtocol
    let notificationsService: NotificationsServiceProtocol
    let searchService: SearchServiceProtocol
    let webViewConfigurationService: WebViewConfigurationServiceProtocol
    let cartService: CartServiceProtocol
    let wishlistService: WishlistServiceProtocol
    let sessionService: SessionServiceProtocol
    let authenticationService: AuthenticationServiceProtocol

    init(isUITest: Bool) {
        self.userDefaults = UserDefaults.standard
        self.apiEndpointService = ApiEndpointService(
            appDelegate: AppDelegate.instance,
            userDefaults: userDefaults,
            usesStoredEndpoint: !isUITest
        )
        self.bffApiKeyService = isUITest
            ? FixedBFFApiKeyService(apiKey: ProcessInfo.uiTestBFFApiKey)
            : BFFApiKeyService(userDefaults: userDefaults, apiEndpointService: apiEndpointService)
        self.webUrlProvider = WebURLProvider(host: ThemedURL.preferredHost, log: log)

        // Assuming Australia for now, to be revised later
        let defaultInitializationCountry = "AU"

        analytics = isUITest
            ? NoOpAnalyticsTracker().eraseToAnyAnalyticsTracker()
            : FirebaseAnalyticsTracker().eraseToAnyAnalyticsTracker()
        reachabilityService = ReachabilityService(monitor: NWPathMonitor())

        // BFF API (GraphQL + REST)
        // Pass false if you wish to remove console clutter
        let restClient = NetworkClient(logRequests: true, logResponses: true, log: log)
        let bffErrorReporter = BFFErrorReporter(analytics: analytics, log: log)
        let customerSessionStore: CustomerSessionStoreProtocol = isUITest
            ? InMemoryCustomerSessionStore()
            : KeychainCustomerSessionStore(log: log)
        let bffDependencies = BFFClientDependencyContainer(
            reachabilityService: reachabilityService,
            restNetworkClient: restClient,
            apiKeyService: bffApiKeyService,
            customerSessionStore: customerSessionStore,
            errorReporter: bffErrorReporter
        )
        let apiUrl = apiEndpointService.apiEndpoint(for: apiEndpointService.currentApiEndpoint)
        log.debug("Initializing BFF API with endpoint \(apiUrl.absoluteString)")
        let bffClient = BFFClientService(
            url: apiUrl,
            logRequests: true, // Pass false if you wish to remove console clutter
            dependencies: bffDependencies,
            log: log
        )
        sessionService = SessionService(bffClient: bffClient, store: customerSessionStore, analytics: analytics)
        authenticationService = AuthenticationService(sessionService: sessionService)

        var providers: [ConfigurationProviderProtocol] = [LocalConfigurationProvider()]

        if !isUITest {
            let firebaseProvider = FirebaseRemoteConfigurationProvider(
                minimumFetchInterval: ReleaseConfigurator.isDebug ? 30 : 1800,
                log: log
            )
            providers.insert(firebaseProvider, at: 0)

            #if DEBUG
            providers.insert(DebugConfigurationProvider.shared, at: 0)
            #endif
        }

        configurationService = ConfigurationService(
            providers: providers,
            authenticationService: authenticationService,
            country: defaultInitializationCountry
        )
        deepLinkService = DeepLinkService(configuration: LinkConfiguration(), log: log)
        hapticsService = HapticsService.instance
        storageService = StorageService()
        recentsService = RecentsService(
            autoSaveEnabled: false,
            storageService: storageService,
            storageKey: ThemedStorageKey.recentSearches.rawValue
        )

        #if DEBUG
        let probeApiKey = bffApiKeyService.currentApiKey
        Task { await BFFConnectivityProbe(baseUrl: apiUrl, apiKey: probeApiKey, log: log).run() }
        #endif
        notificationsService = NotificationsService()

        // API Services
        navigationService = NavigationService(bffClient: bffClient)
        productService = ProductService(bffClient: bffClient)
        searchService = SearchService(bffClient: bffClient)
        webViewConfigurationService = WebViewConfigurationService(bffClient: bffClient, log: log)
        cartService = CartService(
            bffClient: bffClient,
            userDefaults: userDefaults,
            storageKey: StorageKey.cartId.rawValue
        )
        wishlistService = WishlistService(
            store: UserDefaultsStore(
                userDefaults: userDefaults,
                storageKey: StorageKey.wishlistItems.rawValue
            )
        )
    }

    public func resetServices() {
        // Break cyclic dependency: DeepLinkService -> DeepLinkHandler -> ThemedTabCoordinator -> ThemedViewFactory -> ServiceProvider -> DeepLinkService
        deepLinkService.update(handlers: [])
    }
}
