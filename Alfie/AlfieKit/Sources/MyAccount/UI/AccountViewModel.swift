import Combine
import Foundation
import Model
import SharedUI
import SwiftUI

public final class AccountViewModel: AccountViewModelProtocol {
    private let configurationService: ConfigurationServiceProtocol
    private let sessionService: SessionServiceProtocol
    private let makeSettingsView: (@escaping PresentCover) -> AnyView
    private let makeSignInView: (@escaping PresentCover) -> AnyView
    private let navigate: (MyAccountRoute) -> Void
    private var subscriptions: Set<AnyCancellable> = []
    private var isSigningOut = false
    @Published public private(set) var sectionList: [AccountSection] = []
    @Published public private(set) var sessionSection: AccountSection = .signIn
    @Published public private(set) var greeting: String?
    @Published public var fullScreenCover: AnyView?
    @Published public var hasSignOutFailed = false

    public init(
        dependencies: MyAccountDependencyContainer,
        navigate: @escaping (MyAccountRoute) -> Void
    ) {
        self.sessionService = dependencies.sessionService
        self.configurationService = dependencies.configurationService
        self.makeSettingsView = dependencies.makeSettingsView
        self.makeSignInView = dependencies.makeSignInView
        self.navigate = navigate

        setupBindings()
    }

    private func setupBindings() {
        Publishers.CombineLatest(
            configurationService.featureAvailabilityPublisher,
            sessionService.statePublisher
        )
        .sink { [weak self] featureAvailability, sessionState in
            guard let self else { return }
            sectionList = [
                .personalInformation,
                .orders,
                featureAvailability[.wishlist] != nil ? .wishlist : nil,
                .wallet,
                .addressBook,
                .settings,
            ]
            .compactMap { $0 }
            switch sessionState {
            case .signedOut:
                sessionSection = .signIn
                greeting = nil

            case .signedIn(let displayName):
                sessionSection = .signOut
                greeting = L10n.Account.SignedIn.greeting(displayName)
            }
        }
        .store(in: &subscriptions)
    }

    public func didTapWishlist() {
        navigate(.myAccountIntent(.wishlist))
    }

    public func didTapSignIn() {
        fullScreenCover = makeSignInView { [weak self] view in
            self?.fullScreenCover = view
        }
    }

    @MainActor
    public func didTapSignOut() async {
        guard !isSigningOut else { return }

        isSigningOut = true
        defer { isSigningOut = false }
        do {
            try await sessionService.signOut()
        } catch {
            hasSignOutFailed = true
        }
    }

    public func didTapSettings() {
        fullScreenCover = makeSettingsView { [weak self] view in
            self?.fullScreenCover = view
        }
    }
}
