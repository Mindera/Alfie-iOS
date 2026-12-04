import Combine
import Foundation

public protocol SessionServiceProtocol {
    var state: CustomerSessionState { get }
    var statePublisher: AnyPublisher<CustomerSessionState, Never> { get }

    func signInMethod() async throws -> SignInMethod
    func signIn(email: String, password: String) async throws
    func signOut()
}

public extension SessionServiceProtocol {
    var isUserSignedInPublisher: AnyPublisher<Bool, Never> {
        statePublisher.map(\.isSignedIn).eraseToAnyPublisher()
    }
}
