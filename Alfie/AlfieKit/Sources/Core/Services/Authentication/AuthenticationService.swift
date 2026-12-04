import Foundation
import Model

public final class AuthenticationService: AuthenticationServiceProtocol {
    private let sessionService: SessionServiceProtocol

    public var isUserSignedIn: Bool { sessionService.state.isSignedIn }

    public init(sessionService: SessionServiceProtocol) {
        self.sessionService = sessionService
    }
}
