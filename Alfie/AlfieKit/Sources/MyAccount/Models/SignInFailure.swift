import Model

public enum SignInFailure: Error, Equatable {
    case invalidCredentials
    case rateLimited
    case noConnection
    case serverError
    case generic

    init(error: Error) {
        if (error as? BFFRequestError)?.type == .customer(.invalidCredentials) {
            self = .invalidCredentials
            return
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
