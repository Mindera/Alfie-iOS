public enum SignInFailure: Error, Equatable {
    case invalidCredentials
    case notFinished
    case rateLimited
    case noConnection
    case serverError
    case generic

    public init(error: Error) {
        switch (error as? BFFRequestError)?.type {
        case .customer(.invalidCredentials):
            self = .invalidCredentials
            return

        case .customer(.loginStateMismatch):
            self = .notFinished
            return

        default:
            break
        }

        switch FailureKind(error: error) {
        case .rateLimited:
            self = .rateLimited

        case .noConnection:
            self = .noConnection

        case .serverError:
            self = .serverError

        case .generic:
            self = .generic
        }
    }
}
