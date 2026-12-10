import Model

public final class SignInDependencyContainer {
    let sessionService: SessionServiceProtocol

    public init(sessionService: SessionServiceProtocol) {
        self.sessionService = sessionService
    }
}
