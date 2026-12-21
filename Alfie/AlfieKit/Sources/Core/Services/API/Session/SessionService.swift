import Combine
import Foundation
import Model
import UIKit

public final class SessionService: SessionServiceProtocol {
    public static let storedSignInMarkerUserDefaultsKey = "com.alfie.customer.session.marker"

    public var state: CustomerSessionState { stateSubject.value }
    public var statePublisher: AnyPublisher<CustomerSessionState, Never> { stateSubject.eraseToAnyPublisher() }
    public var signInExpiryPublisher: AnyPublisher<Void, Never> { signInExpirySubject.eraseToAnyPublisher() }

    private let bffClient: BFFClientServiceProtocol
    private let store: CustomerSessionStoreProtocol
    private let userDefaults: UserDefaultsProtocol
    private let isProtectedDataAvailable: () -> Bool
    private let analytics: AlfieAnalyticsTracker
    private let now: () -> Date
    private let stateSubject: CurrentValueSubject<CustomerSessionState, Never>
    private let signInExpirySubject = PassthroughSubject<Void, Never>()
    private var subscriptions: Set<AnyCancellable> = []
    private var isStoredSignInDeletePending: Bool

    public init(
        bffClient: BFFClientServiceProtocol,
        store: CustomerSessionStoreProtocol,
        userDefaults: UserDefaultsProtocol,
        isProtectedDataAvailable: @escaping () -> Bool,
        analytics: AlfieAnalyticsTracker,
        now: @escaping () -> Date = Date.init,
        notificationCenter: NotificationCenter = .default
    ) {
        self.bffClient = bffClient
        self.store = store
        self.userDefaults = userDefaults
        self.isProtectedDataAvailable = isProtectedDataAvailable
        self.analytics = analytics
        self.now = now
        self.isStoredSignInDeletePending = !Self.hasStoredSignInMarker(in: userDefaults)
        self.stateSubject = .init(.signedOut)

        if isStoredSignInDeletePending {
            if isProtectedDataAvailable() {
                deleteStoredSignInOfAnotherInstall()
            } else {
                store.forgetWithoutDeleting()
            }
        }
        if let stored = Self.storedState(in: store, now: now) {
            stateSubject.send(stored)
        }
        setupBindings(notificationCenter: notificationCenter)
        bffClient.onSignInExpiry { [weak self] customerToken in
            await self?.expireSignIn(of: customerToken)
        }
    }

    private static func hasStoredSignInMarker(in userDefaults: UserDefaultsProtocol) -> Bool {
        let marker: Bool? = userDefaults.value(for: storedSignInMarkerUserDefaultsKey)
        return marker == true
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
            .sink { [weak self] _ in
                self?.expireSignInPastItsDate()
                MainActor.assumeIsolated { self?.decidePendingDeleteOfStoredSignIn() }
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
        let token = try await bffClient.customerLoginWithPassword(email: email, password: password)
        let displayName = try await bffClient.me(authorizedBy: token).displayName

        try await keep(
            StoredCustomerSession(token: token.token, expiresAt: token.expiresAt, displayName: displayName)
        )
    }

    @MainActor
    private func keep(_ signIn: StoredCustomerSession) throws {
        try store.save(signIn)
        if isStoredSignInDeletePending {
            writeStoredSignInMarker()
        }
        publish(.signedIn(displayName: signIn.displayName))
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

    /// Before first unlock UserDefaults reads as empty, so a missing marker only counts once
    /// protected data is available.
    @MainActor
    private func decidePendingDeleteOfStoredSignIn() {
        guard isStoredSignInDeletePending, isProtectedDataAvailable() else {
            return
        }
        if Self.hasStoredSignInMarker(in: userDefaults) {
            store.recallForgotten()
            isStoredSignInDeletePending = false
        } else {
            deleteStoredSignInOfAnotherInstall()
        }
    }

    private func deleteStoredSignInOfAnotherInstall() {
        do {
            try store.delete()
            writeStoredSignInMarker()
        } catch {
            store.forgetEvenIfDeleteFails()
        }
    }

    private func writeStoredSignInMarker() {
        userDefaults.set(true, for: Self.storedSignInMarkerUserDefaultsKey)
        isStoredSignInDeletePending = false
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
