import Combine
import Foundation
import Model

public final class AuthenticationService: AuthenticationServiceProtocol {
    private let sessionService: SessionServiceProtocol

    public var isUserSignedIn: Bool { sessionService.state.isSignedIn }
    public var isUserSignedInPublisher: AnyPublisher<Bool, Never> {
        sessionService.isSignedInPublisher.removeDuplicates().eraseToAnyPublisher()
    }

    public init(sessionService: SessionServiceProtocol) {
        self.sessionService = sessionService
    }
}
