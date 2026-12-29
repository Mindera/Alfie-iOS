import Combine
import Foundation
import Model
import UIKit

public final class SessionService: SessionServiceProtocol {
    public var state: CustomerSessionState { stateSubject.value }
    public var statePublisher: AnyPublisher<CustomerSessionState, Never> { stateSubject.eraseToAnyPublisher() }
    public var signInExpiryPublisher: AnyPublisher<Void, Never> { signInExpirySubject.eraseToAnyPublisher() }

    private let bffClient: BFFClientServiceProtocol
    private let store: CustomerSessionStoreProtocol
    private let hostedSignInPage: HostedSignInPageProtocol
    private let analytics: AlfieAnalyticsTracker
    private let now: () -> Date
    private let stateSubject: CurrentValueSubject<CustomerSessionState, Never>
    private let signInExpirySubject = PassthroughSubject<Void, Never>()
    private var subscriptions: Set<AnyCancellable> = []

    public init(
        bffClient: BFFClientServiceProtocol,
        store: CustomerSessionStoreProtocol,
        hostedSignInPage: HostedSignInPageProtocol,
        analytics: AlfieAnalyticsTracker,
        now: @escaping () -> Date = Date.init,
        notificationCenter: NotificationCenter = .default
    ) {
        self.bffClient = bffClient
        self.store = store
        self.hostedSignInPage = hostedSignInPage
        self.analytics = analytics
        self.now = now
        self.stateSubject = .init(Self.storedState(in: store, now: now) ?? .signedOut)

        setupBindings(notificationCenter: notificationCenter)
        bffClient.onSignInExpiry { [weak self] customerToken in
            await self?.expireSignIn(of: customerToken)
        }
    }

    private static func storedState(in store: CustomerSessionStoreProtocol, now: () -> Date) -> CustomerSessionState? {
        guard let stored = store.session else {
            return nil
        }
        guard !stored.isExpired(at: now()) else {
            store.forgetEvenIfDeleteFails()
            return nil
        }
        return .signedIn(displayName: stored.displayName)
    }

    private func setupBindings(notificationCenter: NotificationCenter) {
        notificationCenter.publisher(for: UIApplication.didBecomeActiveNotification)
            .merge(with: notificationCenter.publisher(for: UIApplication.protectedDataDidBecomeAvailableNotification))
            .sink { [weak self] _ in
                self?.expireSignInPastItsDate()
                self?.adoptLateStoredSession()
            }
            .store(in: &subscriptions)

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
        try await startSession(with: bffClient.customerLoginWithPassword(email: email, password: password))
    }

    public func signInOnHostedPage() async throws {
        let page = try await bffClient.customerLoginStart()
        guard let callback = try await hostedSignInPage.open(page) else {
            return
        }
        guard let code = callback.queryValue(of: "code"), let state = callback.queryValue(of: "state") else {
            throw BFFRequestError(type: .generic)
        }

        try await startSession(with: bffClient.customerLoginComplete(code: code, state: state))
    }

    private func startSession(with token: CustomerSessionToken) async throws {
        let displayName = try await bffClient.me(authorizedBy: token).displayName

        try store.save(
            StoredCustomerSession(token: token.token, expiresAt: token.expiresAt, displayName: displayName)
        )
        await publish(.signedIn(displayName: displayName))
    }

    @MainActor
    public func signOut() async throws {
        let token = store.session?.token
        try store.delete()
        publish(.signedOut)

        if let token {
            try? await bffClient.customerLogout(token: token)
        }
    }

    /// A stored session the Keychain could not hand over at launch is picked up here, so the
    /// published state never trails the token the BFF client already sends.
    private func adoptLateStoredSession() {
        guard !state.isSignedIn, let stored = Self.storedState(in: store, now: now) else {
            return
        }
        stateSubject.send(stored)
    }

    private func expireSignInPastItsDate() {
        guard state.isSignedIn, let stored = store.session, stored.isExpired(at: now()) else {
            return
        }
        MainActor.assumeIsolated { expireSignIn(of: stored.token) }
    }

    /// Only the stored token's expiry ends the sign-in: a token already signed out, or not yet
    /// signed in, has no sign-in to end.
    @MainActor
    private func expireSignIn(of customerToken: String) {
        guard store.session?.token == customerToken else {
            return
        }
        store.forgetEvenIfDeleteFails()
        guard state.isSignedIn else {
            return
        }
        publish(.signedOut)
        signInExpirySubject.send()
    }

    @MainActor
    private func publish(_ state: CustomerSessionState) {
        stateSubject.send(state)
    }
}

private extension URL {
    func queryValue(of name: String) -> String? {
        URLComponents(url: self, resolvingAgainstBaseURL: false)?
            .queryItems?
            .first { $0.name == name }?
            .value
    }
}
