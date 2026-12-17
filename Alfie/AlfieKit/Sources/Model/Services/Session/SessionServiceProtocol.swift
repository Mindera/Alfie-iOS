import Combine
import Foundation

public protocol SessionServiceProtocol {
    var state: CustomerSessionState { get }
    var statePublisher: AnyPublisher<CustomerSessionState, Never> { get }
    /// Fires on each Sign-in expiry, after the state went to signed out.
    var signInExpiryPublisher: AnyPublisher<Void, Never> { get }

    func signInMethod() async throws -> SignInMethod
    func signIn(email: String, password: String) async throws
    func signInOnHostedPage() async throws -> HostedSignInOutcome
    @MainActor
    func signOut() async throws
}

public extension SessionServiceProtocol {
    var isSignedInPublisher: AnyPublisher<Bool, Never> {
        statePublisher.map(\.isSignedIn).eraseToAnyPublisher()
    }
}
