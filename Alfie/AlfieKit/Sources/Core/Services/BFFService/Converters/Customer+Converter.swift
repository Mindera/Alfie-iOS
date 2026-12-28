import ApolloAPI
import BFFGraph
import Foundation
import Model

extension GraphQLEnum<BFFGraphAPI.CustomerLoginMethod> {
    func convertToSignInMethod() -> SignInMethod? {
        switch self {
        case .case(.password):
            return .password

        case .case(.hosted):
            return .hosted

        case .unknown:
            return nil
        }
    }
}

extension BFFGraphAPI.CustomerSessionTokenFragment {
    func convertToCustomerSessionToken() -> CustomerSessionToken? {
        let formats: [ISO8601DateFormatter.Options] = [
            [.withInternetDateTime, .withFractionalSeconds],
            [.withInternetDateTime],
        ]
        let expiry = formats.lazy.compactMap { options -> Date? in
            let formatter = ISO8601DateFormatter()
            formatter.formatOptions = options
            return formatter.date(from: expiresAt)
        }
        .first

        return expiry.map { CustomerSessionToken(token: token, expiresAt: $0) }
    }
}

extension BFFGraphAPI.CustomerLoginStartFragment {
    func convertToHostedSignInURL() -> URL? {
        guard let url = URL(string: url), url.scheme?.lowercased() == "https" else {
            return nil
        }
        return url
    }
}

extension BFFGraphAPI.CustomerFragment {
    func convertToCustomer() -> Customer {
        Customer(email: email, firstName: firstName)
    }
}
