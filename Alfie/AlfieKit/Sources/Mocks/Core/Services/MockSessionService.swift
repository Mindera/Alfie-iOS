import Combine
import Foundation
import Model

public final class MockSessionService: SessionServiceProtocol {
    private let stateSubject: CurrentValueSubject<CustomerSessionState, Never>

    public var state: CustomerSessionState { stateSubject.value }
    public var statePublisher: AnyPublisher<CustomerSessionState, Never> { stateSubject.eraseToAnyPublisher() }
    private let signInExpirySubject = PassthroughSubject<Void, Never>()
    public var signInExpiryPublisher: AnyPublisher<Void, Never> { signInExpirySubject.eraseToAnyPublisher() }

    public init(state: CustomerSessionState = .signedOut) {
        self.stateSubject = .init(state)
    }

    public var onSignInMethodCalled: (() async throws -> SignInMethod)?
    public func signInMethod() async throws -> SignInMethod {
        guard let method = try await onSignInMethodCalled?() else {
            throw BFFRequestError(type: .emptyResponse)
        }
        return method
    }

    /// Returns the display name the Customer signs in under.
    public var onSignInCalled: ((String, String) async throws -> String)?
    public func signIn(email: String, password: String) async throws {
        guard let displayName = try await onSignInCalled?(email, password) else {
            throw BFFRequestError(type: .emptyResponse)
        }
        stateSubject.send(.signedIn(displayName: displayName))
    }

    /// Returns the display name the Customer signs in under, or `nil` when the Shopper closes the page.
    public var onSignInOnHostedPageCalled: (() async throws -> String?)?
    public func signInOnHostedPage() async throws -> HostedSignInOutcome {
        guard let onSignInOnHostedPageCalled else {
            throw BFFRequestError(type: .emptyResponse)
        }
        guard let displayName = try await onSignInOnHostedPageCalled() else {
            return .closedByShopper
        }
        stateSubject.send(.signedIn(displayName: displayName))
        return .signedIn
    }

    public var onSignOutCalled: (() async throws -> Void)?
    @MainActor
    public func signOut() async throws {
        try await onSignOutCalled?()
        stateSubject.send(.signedOut)
    }

    public func expireSignIn() {
        stateSubject.send(.signedOut)
        signInExpirySubject.send()
    }

    public func send(state: CustomerSessionState) {
        stateSubject.send(state)
    }
}
