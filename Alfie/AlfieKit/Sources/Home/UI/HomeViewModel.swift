import DebugMenu
import Model
import SharedUI
import SwiftUI

public class HomeViewModel: HomeViewModelProtocol, ObservableObject {
    private let configurationService: ConfigurationServiceProtocol
    private let apiEndpointService: ApiEndpointServiceProtocol
    private let bffApiKeyService: BFFApiKeyServiceProtocol
    private let navigate: (HomeRoute) -> Void
    private let showSearch: () -> Void
    private let showScanner: () -> Void

    public var homeTitle: String {
        L10n.Home.title
    }

    public var heroBanners: [HomeHeroBanner] { HomeHeroBanner.placeholders }

    @Published public var fullScreenCover: AnyView?

    init(
        dependencies: HomeDependencyContainer,
        navigate: @escaping (HomeRoute) -> Void,
        showSearch: @escaping () -> Void,
        showScanner: @escaping () -> Void
    ) {
        self.configurationService = dependencies.configurationService
        self.apiEndpointService = dependencies.apiEndpointService
        self.bffApiKeyService = dependencies.bffApiKeyService
        self.navigate = navigate
        self.showSearch = showSearch
        self.showScanner = showScanner
    }

    public func didTapDebugMenu() {
        fullScreenCover = AnyView(
            DebugMenuView(
                viewModel: DebugMenuViewModel(
                    configurationService: configurationService,
                    apiEndpointService: apiEndpointService,
                    bffApiKeyService: bffApiKeyService,
                    closeMenuAction: { [weak self] in self?.fullScreenCover = nil
                    },
                    openForceAppUpdate: { [weak self] in
                        if let configuration = self?.configurationService.forceAppUpdateInfo {
                            self?.fullScreenCover = AnyView(ForceAppUpdateView(configuration: configuration))
                        }
                    },
                    closeEndpointSelection: { [weak self] in self?.fullScreenCover = nil }
                )
            )
        )
    }

    public func didTapMyAccount() {
        navigate(.myAccount(.myAccount))
    }

    public func didTapSearch() {
        showSearch()
    }

    public func didTapScan() {
        showScanner()
    }
}
