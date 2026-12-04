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
        analytics: AlfieAnalyticsTracker
    ) {
        self.bffClient = bffClient
        self.store = store
        self.analytics = analytics
        self.stateSubject = .init(store.session.map { .signedIn(displayName: $0.displayName) } ?? .signedOut)

        setupBindings()
    }

    private func setupBindings() {
        isUserSignedInPublisher
            .removeDuplicates()
            .dropFirst()
            .sink { [analytics] isUserSignedIn in
                analytics.trackUser(isSignedIn: isUserSignedIn)
            }
            .store(in: &subscriptions)
    }

    public func signInMethod() async throws -> SignInMethod {
        try await bffClient.customerLoginMethod()
    }

    public func signIn(email: String, password: String) async throws {
        let token = try await bffClient.customerLoginWithPassword(email: email, password: password)
        // `me` is authorized by the stored token, so the token is stored first, under the email
        // until the Customer's name is known.
        save(token, displayName: email)

        let displayName: String
        do {
            displayName = try await bffClient.me().displayName
        } catch {
            store.delete()
            throw error
        }

        save(token, displayName: displayName)
        await publish(.signedIn(displayName: displayName))
    }

    public func signOut() {
        store.delete()
        stateSubject.send(.signedOut)
    }

    private func save(_ token: CustomerSessionToken, displayName: String) {
        store.save(StoredCustomerSession(token: token.token, expiresAt: token.expiresAt, displayName: displayName))
    }

    @MainActor
    private func publish(_ state: CustomerSessionState) {
        stateSubject.send(state)
    }
}
