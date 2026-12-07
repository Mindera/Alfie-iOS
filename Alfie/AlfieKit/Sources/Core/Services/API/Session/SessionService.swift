import Combine
import Foundation
import Model

public final class SessionService: SessionServiceProtocol {
    public var state: CustomerSessionState { stateSubject.value }
    public var statePublisher: AnyPublisher<CustomerSessionState, Never> { stateSubject.eraseToAnyPublisher() }

    private let bffClient: BFFClientServiceProtocol
    private let store: CustomerSessionStoreProtocol
    private let analytics: AlfieAnalyticsTracker
    private let stateSubject: CurrentValueSubject<CustomerSessionState, Never>
    private var subscriptions: Set<AnyCancellable> = []

    public init(
        bffClient: BFFClientServiceProtocol,
        store: CustomerSessionStoreProtocol,
        analytics: AlfieAnalyticsTracker,
        now: () -> Date = Date.init
    ) {
        self.bffClient = bffClient
        self.store = store
        self.analytics = analytics
        if let stored = store.session, stored.expiresAt <= now() {
            store.delete()
        }
        self.stateSubject = .init(store.session.map { .signedIn(displayName: $0.displayName) } ?? .signedOut)

        setupBindings()
    }

    private func setupBindings() {
        isSignedInPublisher
            .removeDuplicates()
            .dropFirst()
            .sink { [analytics] isSignedIn in
                analytics.trackUser(isSignedIn: isSignedIn)
            }
            .store(in: &subscriptions)
    }

    public func signInMethod() async throws -> SignInMethod {
        try await bffClient.customerLoginMethod()
    }

    public func signIn(email: String, password: String) async throws {
        let token = try await bffClient.customerLoginWithPassword(email: email, password: password)
        let displayName = try await bffClient.me(authorizedBy: token).displayName

        try store.save(
            StoredCustomerSession(token: token.token, expiresAt: token.expiresAt, displayName: displayName)
        )
        await publish(.signedIn(displayName: displayName))
    }

    @MainActor
    public func signOut() {
        store.delete()
        publish(.signedOut)
    }

    @MainActor
    private func publish(_ state: CustomerSessionState) {
        stateSubject.send(state)
    }
}
