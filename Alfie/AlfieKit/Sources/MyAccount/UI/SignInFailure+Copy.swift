import Model
import SharedUI

extension SignInFailure {
    var title: String {
        // swiftlint:disable vertical_whitespace_between_cases
        switch self {
        case .rateLimited:
            L10n.SignIn.Error.RateLimited.title
        case .noConnection:
            L10n.SignIn.Error.NoConnection.title
        case .serverError:
            L10n.SignIn.Error.ServerError.title
        case .invalidCredentials, .notFinished, .generic:
            L10n.SignIn.Error.Generic.title
        }
        // swiftlint:enable vertical_whitespace_between_cases
    }

    var message: String {
        // swiftlint:disable vertical_whitespace_between_cases
        switch self {
        case .invalidCredentials:
            L10n.SignIn.Error.InvalidCredentials.message
        case .notFinished:
            L10n.SignIn.Error.NotFinished.message
        case .rateLimited:
            L10n.SignIn.Error.RateLimited.message
        case .noConnection:
            L10n.SignIn.Error.NoConnection.message
        case .serverError:
            L10n.SignIn.Error.ServerError.message
        case .generic:
            L10n.SignIn.Error.Generic.message
        }
        // swiftlint:enable vertical_whitespace_between_cases
    }
}
